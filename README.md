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

カードエッジは **Gen5 x8 + x8** の独立したエンドポイントです。1 台のホストの x16 スロットで両方を列挙する場合は、x8/x8 の bifurcation を有効にします。[V80 の PCIe 仕様](https://docs.amd.com/r/en-US/ds1013-v80/PCIe-Connector)

| 項目 | PCIe0 | PCIe1 |
| --- | --- | --- |
| カードエッジのレーン番号（0 始まり） | 8–15 | 0–7 |
| GTYP バンク | 102、103 | 104、105 |
| クロック設定 | SRNS（Slot Clock = 0） | SRNS（Slot Clock = 0） |
| CPM5 モード | AXI Bridge | QDMA（AMR） |
| PL 向け BAR | PF0 BAR0/1 | PF1 BAR4/5 |
| PL 側 AXI アドレス | `0x020280000000`–`0x02028001FFFF` | `0x020240000000`–`0x02024001FFFF` |
| CPM → NoC | `CPM_PCIE_NOC_0` | `CPM_PCIE_NOC_1` |
| NoC → PL | `axi_noc_cips/M02_AXI` | `axi_noc_cips/M01_AXI` |
| AXI BRAM Controller | `pcie0_bar0_bram_ctrl` | `pcie_bar4_bram_ctrl` |
| 独立した 128 KiB BRAM | `pcie0_bar0_bram` | `pcie_bar4_bram` |

先頭の x8 は [AMR の PCIe1](https://xilinx.github.io/amr-docs/docs/3.0.0/V80/base-logic.html) です。[CPM5 の GTYP 配置](https://docs.amd.com/r/en-US/pg347-cpm-dma-bridge/GTYP-Quad-and-REFCLK-Placements) と MCIO 変換基板のレーン配線を照合して接続先を確認してください。

両リンクで SRNS を指定しているため、ホスト側も SRNS 対応を確認して SSC を無効にします。V80 は従来どおり、[カードエッジから受けた 100 MHz REFCLK を基板上で両コントローラに分配](https://docs.amd.com/r/en-US/ds1013-v80/Clocking)します。2 ホスト接続で片方から REFCLK を供給する場合、供給元がクロックを停止すると両リンクに影響します。

両 BAR は 64-bit prefetchable で、奇数番号の BAR は上位 32 bit です。ホストからは各 BAR 先頭からのオフセット `0x00000`–`0x1FFFF` を使用します。表の AXI アドレスは CPM で変換した後の値です。

PCIe0 はホストから PL へのアクセス専用です。Bridge Slave と MSI/MSI-X は無効で、新しい BRAM は PS のアドレス空間に割り当てていません。PCIe1 の PF0 BAR0、PF1 BAR0/2、HBM・DDR 経路は維持しています。

各経路の理論帯域は CPM 側の 128 bit × 1 GHz、PL 側の 512 bit × 250 MHz ともに片方向 16 GB/s です。各 BRAM に対する NoC 帯域要求は読み書き各 500 MB/s です。実効帯域はトランザクション長、読み書きの比率、HBM・DDR などの同時利用に依存します。[AMD PG347](https://docs.amd.com/r/en-US/pg347-cpm-dma-bridge/Data-Bandwidth-and-Performance-Tuning) と [PG313](https://docs.amd.com/r/en-US/pg313-network-on-chip/Read-and-Write-Bandwidth) を参照してください。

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
