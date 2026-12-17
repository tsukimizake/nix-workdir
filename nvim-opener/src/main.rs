mod history;
mod nvim;

use std::env;
use std::fs;
use std::path::PathBuf;
use std::sync::Arc;

use anyhow::Result;
use rmcp::handler::server::router::tool::ToolRouter;
use rmcp::handler::server::wrapper::Parameters;
use rmcp::model::{
    CallToolResult, ContentBlock, Implementation, ListResourcesResult, MetaObject,
    PaginatedRequestParams, ReadResourceRequestParams, ReadResourceResponse, ReadResourceResult,
    Resource, ResourceContents, ServerCapabilities, ServerConfig,
};
use rmcp::service::RequestContext;
use rmcp::transport::stdio;
use rmcp::{ErrorData as McpError, RoleServer, ServerHandler, ServiceExt, tool, tool_handler, tool_router};
use schemars::JsonSchema;
use serde::Deserialize;
use serde_json::{Value, json};

use crate::history::{HistoryStore, LinkItem};

const APP_URI: &str = "ui://nvim-opener/app.html";
const APP_MIME: &str = "text/html;profile=mcp-app";

#[derive(Debug, Deserialize, JsonSchema)]
#[serde(rename_all = "camelCase")]
struct NvimLinksParams {
    title: Option<String>,
    links: Option<Vec<LinkItem>>,
}

#[derive(Debug, Deserialize, JsonSchema)]
#[serde(rename_all = "camelCase")]
struct OpenInNvimParams {
    path: String,
    line: Option<u32>,
    #[allow(dead_code)]
    end_line: Option<u32>,
}

#[derive(Clone)]
struct NvimOpenerServer {
    plugin_root: Arc<PathBuf>,
    history: HistoryStore,
    tool_router: ToolRouter<Self>,
}

fn meta_from_value(value: Value) -> MetaObject {
    serde_json::from_value(value).expect("valid meta object")
}

fn resource_meta() -> MetaObject {
    meta_from_value(json!({
        "ui": {
            "prefersBorder": false
        },
        "com.google.antigravity/ui": {
            "scrollable": false
        }
    }))
}

fn structured_result(text: String, structured: Value, is_error: bool) -> CallToolResult {
    let mut res = if is_error {
        CallToolResult::error(vec![ContentBlock::text(text)])
    } else {
        CallToolResult::success(vec![ContentBlock::text(text)])
    };
    res.structured_content = Some(structured);
    res
}

fn attach_tool_meta(
    router: &mut ToolRouter<NvimOpenerServer>,
    name: &str,
    title: &str,
    meta: Value,
) {
    if let Some(route) = router.map.get_mut(name) {
        route.attr.title = Some(title.to_string());
        route.attr.meta = Some(meta_from_value(meta));
    }
}

#[tool_router]
impl NvimOpenerServer {
    fn new(plugin_root: PathBuf, data_dir: PathBuf) -> Self {
        let mut router = Self::tool_router();

        attach_tool_meta(
            &mut router,
            "nvim_links",
            "Neovim Links",
            json!({
                "ui": {
                    "resourceUri": APP_URI,
                    "visibility": ["model", "app"]
                }
            }),
        );
        attach_tool_meta(
            &mut router,
            "nvim_links_panel",
            "Neovim",
            json!({
                "ui": {
                    "resourceUri": APP_URI,
                    "visibility": ["model", "app"]
                },
                "com.google.antigravity/ui": {
                    "entrypoints": [
                        { "type": "aux_pane", "title": "Neovim" }
                    ]
                }
            }),
        );
        attach_tool_meta(
            &mut router,
            "open_in_nvim",
            "Open in Neovim",
            json!({
                "ui": {
                    "visibility": ["app", "model"]
                }
            }),
        );
        attach_tool_meta(
            &mut router,
            "get_history",
            "Get Neovim Link History",
            json!({
                "ui": {
                    "visibility": ["app"]
                }
            }),
        );
        attach_tool_meta(
            &mut router,
            "clear_history",
            "Clear Neovim Link History",
            json!({
                "ui": {
                    "visibility": ["app"]
                }
            }),
        );

        Self {
            plugin_root: Arc::new(plugin_root),
            history: HistoryStore::new(data_dir),
            tool_router: router,
        }
    }

    #[tool(description = "Render clickable code links inline so the user can jump straight to each file and line in Neovim with one click.")]
    async fn nvim_links(&self, Parameters(params): Parameters<NvimLinksParams>) -> CallToolResult {
        let title = params.title.filter(|t| !t.is_empty());
        let links: Vec<LinkItem> = params
            .links
            .unwrap_or_default()
            .into_iter()
            .filter(|item| !item.path.is_empty())
            .map(|mut item| {
                if let Some(l) = item.line
                    && l == 0
                {
                    item.line = None;
                }
                if let Some(e) = item.end_line
                    && e == 0
                {
                    item.end_line = None;
                }
                item
            })
            .collect();

        let count = links.len();
        self.history.push(title.clone(), links.clone());

        let mut payload = json!({
            "mode": "inline",
            "links": links
        });
        if let Some(t) = title {
            payload["title"] = Value::String(t);
        }

        structured_result(format!("Displayed {count} Neovim link(s)."), payload, false)
    }

    #[tool(description = "Open the Neovim Links side pane showing recent clickable code links.")]
    async fn nvim_links_panel(&self) -> CallToolResult {
        let history = self.history.load();
        let count = history.len();
        structured_result(
            format!("Loaded {count} link group(s)."),
            json!({
                "mode": "panel",
                "history": history
            }),
            false,
        )
    }

    #[tool(description = "Open an absolute file path at a line number in a running Neovim instance via its server socket.")]
    async fn open_in_nvim(&self, Parameters(params): Parameters<OpenInNvimParams>) -> CallToolResult {
        let path = params.path;
        let line = params.line.unwrap_or(1).max(1);
        let path_for_task = path.clone();
        let task_result =
            tokio::task::spawn_blocking(move || nvim::open_in_nvim(&path_for_task, line)).await;

        let (ok, detail) = match task_result {
            Ok(Ok(outcome)) => (true, outcome.to_string()),
            Ok(Err(err)) => (false, err.to_string()),
            Err(err) => (false, err.to_string()),
        };

        structured_result(
            detail.clone(),
            json!({
                "ok": ok,
                "path": path,
                "line": line,
                "detail": detail
            }),
            !ok,
        )
    }

    #[tool(description = "Return recent Neovim link groups for the side pane.")]
    async fn get_history(&self) -> CallToolResult {
        let history = self.history.load();
        structured_result(
            "ok".to_string(),
            json!({
                "mode": "panel",
                "history": history
            }),
            false,
        )
    }

    #[tool(description = "Clear stored Neovim link history.")]
    async fn clear_history(&self) -> CallToolResult {
        self.history.clear();
        structured_result(
            "Cleared Neovim link history.".to_string(),
            json!({
                "mode": "panel",
                "history": []
            }),
            false,
        )
    }
}

#[tool_handler(router = self.tool_router)]
impl ServerHandler for NvimOpenerServer {
    fn get_info(&self) -> ServerConfig {
        ServerConfig::new(
            ServerCapabilities::builder()
                .enable_tools()
                .enable_resources()
                .build(),
        )
        .with_server_info(Implementation::new("nvim-opener", "1.0.0"))
    }

    async fn list_resources(
        &self,
        _request: Option<PaginatedRequestParams>,
        _context: RequestContext<RoleServer>,
    ) -> Result<ListResourcesResult, McpError> {
        let resource = Resource::new(APP_URI, "Neovim Links")
            .with_mime_type(APP_MIME)
            .with_meta(resource_meta());
        Ok(ListResourcesResult::with_all_items(vec![resource]))
    }

    async fn read_resource(
        &self,
        request: ReadResourceRequestParams,
        _context: RequestContext<RoleServer>,
    ) -> Result<ReadResourceResponse, McpError> {
        if request.uri != APP_URI {
            return Err(McpError::invalid_params("unknown resource", None));
        }
        let html_path = self.plugin_root.join("assets").join("app.html");
        let html = fs::read_to_string(&html_path)
            .map_err(|e| McpError::internal_error(format!("failed to read app.html: {e}"), None))?;
        let contents = ResourceContents::text(html, APP_URI)
            .with_mime_type(APP_MIME)
            .with_meta(resource_meta());
        Ok(ReadResourceResult::new(vec![contents]).into())
    }
}

fn flag_value(args: &[String], name: &str) -> Option<String> {
    args.iter()
        .position(|a| a == name)
        .and_then(|i| args.get(i + 1))
        .cloned()
}

fn resolve_paths() -> (PathBuf, PathBuf) {
    let args: Vec<String> = env::args().collect();
    let default_root = env::current_exe()
        .ok()
        .and_then(|p| p.parent().and_then(|d| d.parent()).map(PathBuf::from))
        .unwrap_or_else(|| PathBuf::from("."));

    let plugin_root = flag_value(&args, "--plugin-root")
        .or_else(|| env::var("PLUGIN_ROOT").ok())
        .map(PathBuf::from)
        .unwrap_or(default_root);

    let data_dir = flag_value(&args, "--data-dir")
        .or_else(|| env::var("PLUGIN_DATA").ok())
        .map(PathBuf::from)
        .unwrap_or_else(|| plugin_root.join("data"));

    (plugin_root, data_dir)
}

#[tokio::main]
async fn main() -> Result<()> {
    let (plugin_root, data_dir) = resolve_paths();
    let server = NvimOpenerServer::new(plugin_root, data_dir);
    let service = server.serve(stdio()).await?;
    service.waiting().await?;
    Ok(())
}
