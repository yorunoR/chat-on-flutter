# AGENTS.md

## リポジトリ

- `api/`: Hono + Drizzle ORM + PostgreSQL の API サーバー。詳細は `api/docs/README.md` から読む。
- `mobile/`: Flutter アプリ (Android / iOS / PWA) (作成予定)。
- `docs/`: このリポジトリのドキュメント。
- `chat-on-hono/`: 参考用のディレクトリ。読み込み専用で編集しない。完成後に削除予定。
- `containers/`, `compose.yaml`, `Makefile`: 開発環境。

## ドキュメント

- ドキュメントは `docs/` に `NN_日本語タイトル.md` の形式で追加し、`docs/README.md` の目次にも追記する。
- コード修正・構成変更のたびに、対応するドキュメントを同じ変更内で更新する。
- コードを見ればわかる内容 (設定値、コマンド一覧など) は書き写さず、理由・意図、手順、複数ファイルにまたがる規約など、コードから読み取りにくいことを書く。

## 作業環境

- AI エージェントは `ai` コンテナ内で動く。
- `ai` コンテナには Flutter SDK、`mobile` コンテナには Flutter SDK と Android SDK が入っている (エミュレータなし)。
- Linux 環境では iOS のビルド・実行はできない。Android エミュレータも使わない (詳細は `docs/02_開発環境.md`)。
- `api/` の変更後は `api/` で `pnpm lint` と `pnpm type` を通す。規約は `api/docs/` に従う。
- `mobile/` の Flutter コマンド (`flutter analyze` / `flutter test` など) は、`ai` コンテナでは `/mobile` で実行する (`mobile` コンテナと同じ絶対パス・pub キャッシュにするため)。

## ルール

- コミットメッセージは `changelog.config.js` (git-cz) の形式 `{emoji}{type}: {subject}` に従う。
- Riverpod では、変更されない値や依存は関数型 Provider (`Provider` など)、変更される状態はクラス型 Notifier (`NotifierProvider` / `AsyncNotifierProvider`) で管理する。
