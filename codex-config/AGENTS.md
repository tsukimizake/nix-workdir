- Markdown の二重アスタリスク（`**`）による強調を使用しない
- Python を一切使用しない。実装、ビルド、テスト、ローカル配信、デプロイ、補助スクリプトにも Python を使わない
- シェルスクリプト、`justfile` のレシピ、コマンド例などは Nushell で書く
- プロンプトで明示的に指定されたTODOコメントなどを除き、一切コメントを書かないこと。
- 既存のコードの関数の分け方や命名規則などを読んで合わせること


## elm
画面のボタンには既存の共通ボタン部品を使う。`Html.Styled.button` や `Html.button` の直接使用は共通ボタン部品の実装内に限る。既存部品で要件を満たせない場合はユーザーに判断を仰ぐ


## Elmのフォームとボタン

`frontend/src/*/Page/` 配下の画面では、対象アプリの既存の共通部品を使う。`Html` や `Html.Styled` の `form`、`button`、`input`、`select`、`textarea` の直接使用は共通部品の実装内に限る。既存部品で要件を満たせない場合はユーザーに判断を仰ぐ。

- フォームは `Main.Parts.Form.genericForm` や `Main.Parts.Form.Unauthenticated.form_` を使う。
- ボタンは `Main.Parts.Form.button_` や `Main.Parts.Form.Unauthenticated.submitButton` を使う。
- 入力欄は `Main.Parts.Form.textField`、`selectField`、`textArea` などを使う。
