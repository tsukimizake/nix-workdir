import {
  App,
  applyDocumentTheme,
  applyHostStyleVariables,
} from '@modelcontextprotocol/ext-apps';
import './elm.js';

type OpenRequest = {
  id: string;
  path: string;
  line: number;
  endLine: number | null;
};

type ElmPorts = {
  onPayload: { send: (data: unknown) => void };
  onOpenResult: { send: (data: { id: string; ok: boolean }) => void };
  openInNvim: { subscribe: (cb: (req: OpenRequest) => void) => void };
  refreshHistory: { subscribe: (cb: () => void) => void };
  clearHistory: { subscribe: (cb: () => void) => void };
};

declare global {
  interface Window {
    Elm: {
      Main: {
        init: (opts: { node: HTMLElement | null }) => { ports: ElmPorts };
      };
    };
  }
}

const elmApp = window.Elm.Main.init({
  node: document.getElementById('root'),
});

const app = new App({ name: 'Neovim Opener', version: '1.0.0' }, {});

function applyContext() {
  const ctx = app.getHostContext();
  if (ctx?.theme) {
    applyDocumentTheme(ctx.theme);
  }
  if (ctx?.styles?.variables) {
    applyHostStyleVariables(ctx.styles.variables);
  }
}

app.ontoolinput = ({ arguments: args }) => {
  const a = args as { title?: string; links?: unknown[] } | undefined;
  if (a?.links && a.links.length > 0) {
    elmApp.ports.onPayload.send({
      mode: 'inline',
      title: a.title ?? null,
      links: a.links,
    });
  }
};

app.ontoolresult = (result) => {
  if (result.structuredContent) {
    elmApp.ports.onPayload.send(result.structuredContent);
  }
};

app.onhostcontextchanged = () => {
  applyContext();
};

elmApp.ports.openInNvim.subscribe(async (req) => {
  try {
    const res = await app.callServerTool({
      name: 'open_in_nvim',
      arguments: {
        path: req.path,
        line: req.line,
        ...(req.endLine ? { endLine: req.endLine } : {}),
      },
    });
    const sc = res.structuredContent as { ok?: boolean } | undefined;
    const ok = !res.isError && sc?.ok !== false;
    elmApp.ports.onOpenResult.send({ id: req.id, ok });
  } catch {
    elmApp.ports.onOpenResult.send({ id: req.id, ok: false });
  }
});

elmApp.ports.refreshHistory.subscribe(async () => {
  const res = await app.callServerTool({ name: 'get_history', arguments: {} });
  if (res.structuredContent) {
    elmApp.ports.onPayload.send(res.structuredContent);
  }
});

elmApp.ports.clearHistory.subscribe(async () => {
  const res = await app.callServerTool({ name: 'clear_history', arguments: {} });
  if (res.structuredContent) {
    elmApp.ports.onPayload.send(res.structuredContent);
  }
});

app.connect().then(() => {
  applyContext();
});
