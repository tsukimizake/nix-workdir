use std::env;
use std::fmt;
use std::fs;
use std::io;
use std::path::{Path, PathBuf};
use std::process::{Command, ExitStatus};

use thiserror::Error;

#[derive(Debug, Error)]
pub enum NvimError {
    #[error("path must be an absolute path: {0}")]
    RelativePath(PathBuf),
    #[error("failed to execute {command}: {source}")]
    Spawn {
        command: &'static str,
        #[source]
        source: io::Error,
    },
    #[error("{command} exited with {status}: {stderr}")]
    CommandFailed {
        command: &'static str,
        status: ExitStatus,
        stderr: String,
    },
    #[error("{command} exited with {status}")]
    ExitFailure {
        command: &'static str,
        status: ExitStatus,
    },
}

#[derive(Debug, Clone)]
pub enum OpenOutcome {
    Existing { cwd: PathBuf },
    NewWindow,
}

impl fmt::Display for OpenOutcome {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Existing { cwd } => write!(f, "opened in nvim ({})", cwd.display()),
            Self::NewWindow => f.write_str("opened new Ghostty window"),
        }
    }
}

struct NvimInstance {
    socket: PathBuf,
    cwd: PathBuf,
    cwd_len: usize,
}

fn find_nvim_binary() -> PathBuf {
    for candidate in [
        "/opt/homebrew/bin/nvim",
        "/usr/local/bin/nvim",
        "/run/current-system/sw/bin/nvim",
    ] {
        let p = PathBuf::from(candidate);
        if p.is_file() {
            return p;
        }
    }
    PathBuf::from("nvim")
}

fn resolve_tmpdir() -> PathBuf {
    if let Ok(val) = env::var("TMPDIR") {
        let trimmed = val.trim();
        if !trimmed.is_empty() {
            return PathBuf::from(trimmed);
        }
    }
    if let Ok(output) = Command::new("/usr/bin/getconf")
        .arg("DARWIN_USER_TEMP_DIR")
        .output()
        && output.status.success()
    {
        let s = String::from_utf8_lossy(&output.stdout).trim().to_string();
        if !s.is_empty() {
            return PathBuf::from(s);
        }
    }
    PathBuf::from("/tmp")
}

fn find_nvim_sockets(tmpdir: &Path) -> Vec<PathBuf> {
    let mut sockets = Vec::new();
    let Ok(top_entries) = fs::read_dir(tmpdir) else {
        return sockets;
    };
    for top in top_entries.flatten() {
        let top_name = top.file_name();
        let Some(top_str) = top_name.to_str() else {
            continue;
        };
        if !top_str.starts_with("nvim.") {
            continue;
        }
        let Ok(mid_entries) = fs::read_dir(top.path()) else {
            continue;
        };
        for mid in mid_entries.flatten() {
            let Ok(leaf_entries) = fs::read_dir(mid.path()) else {
                continue;
            };
            for leaf in leaf_entries.flatten() {
                let leaf_name = leaf.file_name();
                let Some(leaf_str) = leaf_name.to_str() else {
                    continue;
                };
                if leaf_str.starts_with("nvim.") && leaf_str.ends_with(".0") {
                    sockets.push(leaf.path());
                }
            }
        }
    }
    sockets
}

fn list_nvim_instances(nvim_bin: &Path) -> Vec<NvimInstance> {
    let tmpdir = resolve_tmpdir();
    let mut instances = Vec::new();
    for socket in find_nvim_sockets(&tmpdir) {
        let Ok(output) = Command::new(nvim_bin)
            .arg("--server")
            .arg(&socket)
            .arg("--remote-expr")
            .arg("getcwd()")
            .output()
        else {
            continue;
        };
        if !output.status.success() {
            continue;
        }
        let cwd_str = String::from_utf8_lossy(&output.stdout).trim().to_string();
        if cwd_str.is_empty() {
            continue;
        }
        let cwd_len = cwd_str.len();
        instances.push(NvimInstance {
            socket,
            cwd: PathBuf::from(cwd_str),
            cwd_len,
        });
    }
    instances
}

fn check_output(command: &'static str, output: std::process::Output) -> Result<(), NvimError> {
    if output.status.success() {
        return Ok(());
    }
    let stderr = String::from_utf8_lossy(&output.stderr).trim().to_string();
    if stderr.is_empty() {
        Err(NvimError::ExitFailure {
            command,
            status: output.status,
        })
    } else {
        Err(NvimError::CommandFailed {
            command,
            status: output.status,
            stderr,
        })
    }
}

fn send_to_nvim(
    nvim_bin: &Path,
    socket: &Path,
    abs_file: &Path,
    line: u32,
) -> Result<(), NvimError> {
    let _ = Command::new(nvim_bin)
        .arg("--server")
        .arg(socket)
        .arg("--remote-send")
        .arg(r"<C-\><C-N>")
        .output();

    let remote = Command::new(nvim_bin)
        .arg("--server")
        .arg(socket)
        .arg("--remote")
        .arg(abs_file)
        .output()
        .map_err(|source| NvimError::Spawn {
            command: "nvim --remote",
            source,
        })?;
    check_output("nvim --remote", remote)?;

    let jump = Command::new(nvim_bin)
        .arg("--server")
        .arg(socket)
        .arg("--remote-send")
        .arg(format!("{line}Gzz"))
        .output()
        .map_err(|source| NvimError::Spawn {
            command: "nvim --remote-send",
            source,
        })?;
    check_output("nvim --remote-send", jump)?;

    Ok(())
}

pub fn open_in_nvim(file: &str, line: u32) -> Result<OpenOutcome, NvimError> {
    let raw_path = Path::new(file);
    if !raw_path.is_absolute() {
        return Err(NvimError::RelativePath(raw_path.to_path_buf()));
    }
    let abs_file = fs::canonicalize(raw_path).unwrap_or_else(|_| raw_path.to_path_buf());
    let safe_line = line.max(1);
    let nvim_bin = find_nvim_binary();
    let instances = list_nvim_instances(&nvim_bin);

    let best_match = instances
        .iter()
        .filter(|inst| abs_file == inst.cwd || abs_file.starts_with(&inst.cwd))
        .max_by_key(|inst| inst.cwd_len);

    if let Some(target) = best_match.or_else(|| instances.first()) {
        send_to_nvim(&nvim_bin, &target.socket, &abs_file, safe_line)?;
        return Ok(OpenOutcome::Existing {
            cwd: target.cwd.clone(),
        });
    }

    let status = Command::new("/usr/bin/open")
        .arg("-na")
        .arg("Ghostty")
        .arg("--args")
        .arg("-e")
        .arg(&nvim_bin)
        .arg(format!("+{safe_line}"))
        .arg(&abs_file)
        .status()
        .map_err(|source| NvimError::Spawn {
            command: "open Ghostty",
            source,
        })?;

    if !status.success() {
        return Err(NvimError::ExitFailure {
            command: "open Ghostty",
            status,
        });
    }
    Ok(OpenOutcome::NewWindow)
}
