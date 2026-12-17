import {
  App,
  applyDocumentTheme,
  applyHostStyleVariables,
} from '@modelcontextprotocol/ext-apps';

type LinkItem = {
  path: string;
  line?: number;
  endLine?: number;
  label?: string;
  description?: string;
};

type HistoryGroup = {
  timestamp?: string;
  title?: string;
  links: LinkItem[];
};

type StructuredPayload = {
  mode?: 'inline' | 'panel';
  title?: string;
  links?: LinkItem[];
  history?: HistoryGroup[];
};

const app = new App({ name: 'Neovim Opener', version: '1.0.0' }, {});
const root = document.getElementById('root')!;
let currentMode: 'inline' | 'panel' = 'inline';

function applyContext() {
  const ctx = app.getHostContext();
  if (ctx?.theme) {
    applyDocumentTheme(ctx.theme);
  }
  if (ctx?.styles?.variables) {
    applyHostStyleVariables(ctx.styles.variables);
  }
}

function basename(p: string): string {
  const parts = p.split('/').filter(Boolean);
  return parts.length > 0 ? parts[parts.length - 1] : p;
}

function parentHint(p: string): string {
  const parts = p.split('/').filter(Boolean);
  if (parts.length <= 1) return '';
  const parent = parts.slice(Math.max(0, parts.length - 3), parts.length - 1);
  return parent.join('/');
}

function formatLoc(item: LinkItem): string {
  const name = item.label || basename(item.path);
  if (item.line && item.line > 0) {
    if (item.endLine && item.endLine > item.line) {
      return `${name}:${item.line}-${item.endLine}`;
    }
    return `${name}:${item.line}`;
  }
  return name;
}

function createLinkButton(item: LinkItem): HTMLButtonElement {
  const btn = document.createElement('button');
  btn.className = 'link-row';
  btn.type = 'button';
  btn.title = item.path;

  const left = document.createElement('div');
  left.className = 'link-main';

  const top = document.createElement('div');
  top.className = 'link-top';

  const loc = document.createElement('span');
  loc.className = 'link-loc';
  loc.textContent = formatLoc(item);
  top.appendChild(loc);

  const hint = parentHint(item.path);
  if (hint) {
    const dir = document.createElement('span');
    dir.className = 'link-dir';
    dir.textContent = hint;
    top.appendChild(dir);
  }

  left.appendChild(top);

  if (item.description) {
    const desc = document.createElement('div');
    desc.className = 'link-desc';
    desc.textContent = item.description;
    left.appendChild(desc);
  }

  const badge = document.createElement('span');
  badge.className = 'link-badge';
  badge.textContent = 'nvim';

  btn.appendChild(left);
  btn.appendChild(badge);

  btn.addEventListener('click', async () => {
    badge.textContent = '...';
    btn.classList.remove('ok', 'err');
    try {
      const res = await app.callServerTool({
        name: 'open_in_nvim',
        arguments: {
          path: item.path,
          line: item.line ?? 1,
          ...(item.endLine ? { endLine: item.endLine } : {}),
        },
      });
      const sc = res.structuredContent as { ok?: boolean; detail?: string } | undefined;
      if (res.isError || sc?.ok === false) {
        badge.textContent = 'error';
        btn.classList.add('err');
      } else {
        badge.textContent = 'opened';
        btn.classList.add('ok');
        window.setTimeout(() => {
          badge.textContent = 'nvim';
          btn.classList.remove('ok');
        }, 1400);
      }
    } catch {
      badge.textContent = 'error';
      btn.classList.add('err');
    }
  });

  return btn;
}

function renderInline(title: string | undefined, links: LinkItem[]) {
  root.innerHTML = '';
  const container = document.createElement('div');
  container.className = 'card inline-card';

  if (title) {
    const header = document.createElement('div');
    header.className = 'header';
    const h = document.createElement('span');
    h.className = 'title';
    h.textContent = title;
    header.appendChild(h);
    container.appendChild(header);
  }

  if (links.length === 0) {
    const empty = document.createElement('div');
    empty.className = 'empty';
    empty.textContent = 'No links.';
    container.appendChild(empty);
  } else {
    const list = document.createElement('div');
    list.className = 'list';
    for (const item of links) {
      list.appendChild(createLinkButton(item));
    }
    container.appendChild(list);
  }

  root.appendChild(container);
}

function renderPanel(history: HistoryGroup[]) {
  root.innerHTML = '';
  const container = document.createElement('div');
  container.className = 'card panel-card';

  const header = document.createElement('div');
  header.className = 'header';

  const h = document.createElement('span');
  h.className = 'title';
  h.textContent = 'Neovim Links';

  const actions = document.createElement('div');
  actions.className = 'actions';

  const refreshBtn = document.createElement('button');
  refreshBtn.className = 'action-btn';
  refreshBtn.type = 'button';
  refreshBtn.textContent = 'Refresh';
  refreshBtn.addEventListener('click', async () => {
    const res = await app.callServerTool({ name: 'get_history', arguments: {} });
    const sc = res.structuredContent as StructuredPayload | undefined;
    renderPanel(sc?.history ?? []);
  });

  const clearBtn = document.createElement('button');
  clearBtn.className = 'action-btn';
  clearBtn.type = 'button';
  clearBtn.textContent = 'Clear';
  clearBtn.addEventListener('click', async () => {
    await app.callServerTool({ name: 'clear_history', arguments: {} });
    renderPanel([]);
  });

  actions.appendChild(refreshBtn);
  actions.appendChild(clearBtn);
  header.appendChild(h);
  header.appendChild(actions);
  container.appendChild(header);

  if (history.length === 0) {
    const empty = document.createElement('div');
    empty.className = 'empty';
    empty.textContent = 'No recent Neovim links yet.';
    container.appendChild(empty);
  } else {
    const groups = document.createElement('div');
    groups.className = 'groups';
    for (const g of history) {
      const section = document.createElement('div');
      section.className = 'group';
      if (g.title || g.timestamp) {
        const gh = document.createElement('div');
        gh.className = 'group-title';
        gh.textContent = g.title || g.timestamp || '';
        section.appendChild(gh);
      }
      const list = document.createElement('div');
      list.className = 'list';
      for (const item of g.links) {
        list.appendChild(createLinkButton(item));
      }
      section.appendChild(list);
      groups.appendChild(section);
    }
    container.appendChild(groups);
  }

  root.appendChild(container);
}

function renderPayload(payload: StructuredPayload | undefined) {
  if (!payload) {
    renderInline(undefined, []);
    return;
  }
  if (payload.mode === 'panel' || Array.isArray(payload.history)) {
    currentMode = 'panel';
    renderPanel(payload.history ?? []);
  } else {
    currentMode = 'inline';
    renderInline(payload.title, payload.links ?? []);
  }
}

app.ontoolinput = ({ arguments: args }) => {
  const a = args as StructuredPayload | undefined;
  if (a?.links && a.links.length > 0) {
    renderInline(a.title, a.links);
  }
};

app.ontoolresult = (result) => {
  renderPayload(result.structuredContent as StructuredPayload | undefined);
};

app.onhostcontextchanged = () => {
  applyContext();
};

await app.connect();
applyContext();

if (currentMode === 'panel') {
  const res = await app.callServerTool({ name: 'get_history', arguments: {} });
  renderPayload(res.structuredContent as StructuredPayload | undefined);
}
