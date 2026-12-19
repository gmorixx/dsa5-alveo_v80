# dsa5-hw

AMD Alveo V80 の AMR ベースハードウェア設計を元にした独立リポジトリです。

## 取得元

- リポジトリ: https://github.com/Xilinx/amr_vivado_designs
- コミット: `fb12f13808b70adaf002a3f2a25c85434cbd3643`
- 元のディレクトリ: `alveo_v80/platforms/v80_base`
- Vivado: 取得元の指定は 2026.1。使用する AMR リリースに対応するツール版を選択してください。

V80 の SDT 生成スクリプト (`alveo_v80/platforms/scripts/gen_sdt.tcl`) も `scripts/` に取り込んでいます。AMD のソースとライセンスは保持しています。

## 構成

| パス | 内容 |
| --- | --- |
| `ip/` | V80 の SMBus IP リポジトリ |
| `scripts/` | BD、XSA、SDT の生成 Tcl |
| `xdc/` | AMD 標準の実装制約 |
| `Makefile` | Vivado ビルドの入口 |
| `project/` | Vivado の生成プロジェクト |
| `project_sdt/` | SDT の生成物 |

## ビルド

Vivado の環境を有効化し、リポジトリ直下で実行します。

```bash
make help
make xsa JOBS=8
make sdt
```

`make xsa` と `make sdt` をまとめて実行する場合は `make all` を使用します。生成物は Git 管理外です。
