# dsa5-alveo_v80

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
| `bd/` | 保存済みの BD と関連 XCI |
| `ip/` | V80 の SMBus IP リポジトリ |
| `scripts/` | BD、XSA、SDT の生成 Tcl |
| `xdc/` | AMD 標準の実装制約 |
| `Makefile` | Vivado ビルドの入口 |
| `revisions.lock` | HW の取り込み元と AMR の固定コミット |
| `external/amr/` | `make amr` が取得する AMD 公式 AMR の作業コピー（Git 管理外） |
| `project/` | Vivado の生成プロジェクト |
| `project_sdt/` | SDT の生成物 |
| `build/` | AMC の BSP、ファームウェア、OSPI イメージ（Git 管理外） |

## 開発

```bash
make project
make gui
```

Vivado は `bd/v80_base/v80_base.bd`、`ip/` と `xdc/` のソースを直接参照します。BD の変更後は Validate Design と保存を行い、`.bd` と関連する `.xci` を Git 管理します。新規 clone 後は保存済み BD を使ってプロジェクトを生成します。保存済み BD がない場合は、標準の `scripts/config_bd.tcl` から初期 BD を作成します。

### PCIe の PL 向け BAR

カードエッジ PCIe（CPM PCIe1、Gen5 x8）の PF1 に 128 KiB の BAR4 を追加しています。BAR4 は 64-bit prefetchable な AXI Bridge Master で、BAR5 はその上位 32 bit です。

| 項目 | 設定 |
| --- | --- |
| PCIe BAR | PF1 BAR4、128 KiB |
| PL 側 AXI アドレス | `0x020240000000`–`0x02024001FFFF` |
| NoC PL ポート | `axi_noc_cips/M01_AXI` |
| AXI4-MM | 512 bit、250 MHz（理論値 16 GB/s） |
| PL メモリ | `pcie_bar4_bram_ctrl`、`pcie_bar4_bram`（128 KiB BRAM） |

BRAM の NoC 経路は `CPM_PCIE_NOC_1` を使用し、既存の PF0 BAR0、PF1 BAR0/2、HBM/DDR 経路の設定を保持します。新規経路の NoC 帯域要求は読み書き各 500 MB/s です。PCIe BAR アクセスの実効帯域はホストのトランザクションと NoC の競合に依存します。

## ビルド

Vivado の環境を有効化し、リポジトリ直下で実行します。

```bash
make help
make xsa JOBS=8
make sdt
```

`make xsa` と `make sdt` をまとめて実行する場合は `make all` を使用します。生成物は Git 管理外です。

## AMI 用の V80 イメージを生成する

Vivado と Cortex-R5 用ツールチェーンを含む AMD Vitis の環境を有効にします。
このリポジトリでは Vivado 2026.2 で `make project` を確認しています。

```bash
make amr             # 固定コミットの取得または照合
make amc-check       # AMR とツールの確認のみ
make amc JOBS=8      # 事前確認、XSA 生成、AMC と OSPI イメージ生成
```

最初の 2 コマンドは任意です。`make amc` は `make amc-check` に成功してから
`make xsa` を呼び、`project/v80_base.xsa` を [AMD 公式の AMC ビルドスクリプト](https://github.com/Xilinx/amr/blob/c21a01b618be35511b2d88a8946bd8859639c713/fw/AMC/scripts/build.sh)
に `-profile v80 -xsa <絶対パス>` で渡します。スクリプトが SDT と BSP を生成するため、
事前の `make sdt` は不要です。`JOBS` は Vivado の並列数です。
引数なしの `make` はヘルプを表示し、`make all` は XSA と SDT のみを生成します。

| 出力 | 用途 |
|---|---|
| `build/build_amc/amr_ospi.bin` | AMI の `cfgmem_program` 用のイメージ |
| `build/build_amc/amr_ospi_fpt.bin` | フラッシュパーティションテーブルを含む初期化用イメージ |
| `build/build_amc/amc.elf` | Cortex-R5 で動作する AMC ファームウェア |

`make amc` はイメージ生成までを行います。カードへの書き込みは実行しません。
既存の `build/amc_bsp/` と `build/build_amc/` は AMC ビルドごとに再作成されます。
必要な環境には `XILINX_VIVADO`、`XILINX_VITIS`、`sdtgen`、`empyro`、
`bootgen`、`armr5-none-eabi-*`、CMake、Python 3 が含まれます。

### AMR のバージョン固定

`make amr` は [Xilinx/amr](https://github.com/Xilinx/amr) を `external/amr/` に取得し、
`revisions.lock` の `AMR` 行にあるコミットをチェックアウトします。
通常の `git clone` で開始できます。初回は GitHub への接続が必要です。
更新する場合は `AMR` 行のコミット ID を変更して `make amr` を実行します。
`external/amr/` に未コミットの変更がある場合は処理を中止します。
`make clean` は取得済みの AMR を保持します。
