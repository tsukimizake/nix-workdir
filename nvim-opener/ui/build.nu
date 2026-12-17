const UI_DIR = path self | path dirname

def main [] {
    let out_html = ($UI_DIR | path dirname | path join "assets/app.html")
    let bundle = (
        ^($UI_DIR | path join "node_modules/.bin/esbuild")
            ($UI_DIR | path join "app.ts")
            --bundle
            --format=esm
            --minify
        | complete
    )
    if $bundle.exit_code != 0 {
        error make { msg: $bundle.stderr }
    }
    let safe_js = ($bundle.stdout | str replace --all "</script" "<\\/script")
    let tpl = (open --raw ($UI_DIR | path join "template.html"))
    let html = ($tpl | str replace "__BUNDLE__" $safe_js)
    mkdir ($out_html | path dirname)
    $html | save --force $out_html
    let size = ($html | str length)
    print $"wrote ($out_html) ($size) bytes"
}
