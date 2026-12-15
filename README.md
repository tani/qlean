# QLean

Lean 4.36.0 の証明を再検査し、証明項の穴に入る候補を量子探索する実験実装です。型検査規則と量子回路は Q#、回路生成と実行制御は Python、全件検査の評価器は C++ で実装しています。量子回路は CPU 上でシミュレートします。

## 教科書『型判断から量子回路へ』

情報科学の学部生向けに、Lean の型判断から Q# の量子回路までを全6章で解説します。恒等関数の証明を復元し、`Eq.trans` の証明探索を例に、論理式が可逆回路に変わる過程をたどります。

- [PDF版（全40ページ）](docs/QLean-Expanded.pdf)には、実習3題と解答付きの演習・発展問題18題を収録しています。
- [対話型HTML版](docs/QLean-Expanded.html)は、ファイルをダウンロードしてブラウザで開いてください。正解の数や反復回数と探索の成功率の関係などを、5つの実験で確かめられます。

## 最初の検査

Linux、Python 3.12、QDK 1.35.0、GNU Make、OpenMP 対応の g++、GMP で動作確認しています。以下は Debian / Ubuntu でリポジトリのルートから実行する例です。

```sh
sudo apt-get install python3 python3-venv make g++ libgmp-dev
python3 -m venv .venv
. .venv/bin/activate
python -m pip install -r requirements.txt
python check.py --fragment tests/data/id.ndjson
make test-std
```

`check.py` は小さな恒等関数を検査します。`make test-std` は時間換算と乗算の回帰試験です。計算結果を改変した入力が両バックエンドで拒否されることも確認します。ここまでは Lean のインストールは不要です。

## 標準ライブラリと証明探索

`lean-toolchain` で指定した Lean 4.36.0 の `leanexport` を PATH に通してください。全件検査と探索用の入力は必要に応じて生成します。生成したファイルの SHA-256 は [inputs.sha256](inputs.sha256) と照合します。

```sh
make inputs
make std
python oracle.py Eq.trans
```

`Std.ndjson` には Init も含まれます。全件検査の期待値は `ACCEPT checked=99306 rules=1660` です。`Eq.trans` の探索では16候補からアドレス 1 を探します。正解の測定確率は3反復で約96.13%です。

| コマンド | 目的 |
|---|---|
| `make init` / `make std` | 各エクスポートを全件検査 |
| `make test` | ゲート、型検査、閉性、項合成の回帰試験 |
| `make oracle-test` | 記号実行、干渉、算術、抽象機械、証明修復の試験 |
| `make exact` | 現在のソースから4本の QIR を生成し、確率と補助ビットを厳密に検算 |
| `make proof-core` | Lean 単体で[参照コンパイラの正当性](docs/compiler.md)と回帰例を検証 |
| `make proof` | 一般証明に加え、Q# の判定表と生成回路の一致を Lean で証明し、公式カーネルと照合 |
| `make clean` | ビルド生成物を削除。全件検査用の入力は保持 |

## 実装を読む

- [型検査と実行表現](docs/kernel.md) は [src/Check.qs](src/Check.qs) を起点に、宇宙レベルの比較、型の照合、簡約を説明します。
- [証明探索と修復](docs/search.md) は [src/Oracle.qs](src/Oracle.qs) の位相反転と探索、[proof/](proof/) の形式化を説明します。
- [qlean/](qlean/) に Python の変換器と実行制御、[cpp/](cpp/) に評価器、[tests/](tests/) にテスト、[examples/](examples/) に探索例があります。生成した実行ファイル、ヘッダ、QIR は `build/` に置きます。

## 保証の範囲

宣言の管理とメモ化は古典処理です。帰納型の厳密正値性や再帰子の生成は独立に検証していません。Lean 公式カーネルとの一般的な同値性も未証明です。実験から実機での高速化は結論できません。

Lean 由来のデータには [LICENSE-Lean](LICENSE-Lean) が適用されます。初回の[検査記録と照合結果](https://github.com/tani/qlean/tree/34aed9cf03952b858060b57ee080a595f626b639/evidence)は旧コミットで参照できます。
