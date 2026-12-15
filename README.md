# QLean Std

Lean 4.36.0 の `leanexport Std` を Q# と CPU のハイブリッド検査器で再検査します。テストした入力は Lean 4.36.0 から生成した `Std.ndjson` です。Std が依存する Init の宣言をすでに含みます。2ファイルの連結は不要です。

## 検査結果

**ACCEPT**　Q# 併用版と古典版で各99,306宣言と1,660規則を受理しました。実行時には両方の処理とほかの作業が一部重なっています。時間は実行記録であり、同条件の速度比較には使えません。

| 経路 | スレッド | 準備 | 読み込みと照合 | 検査と転送 | 合計 |
|---|---:|---:|---:|---:|---:|
| Q# 併用 | 4 | 0.311 秒 | 80.624 秒 | 101.695 秒 | 182.630 秒 |
| 古典 | 3 | 0.010 秒 | 74.682 秒 | 57.561 秒 | 132.253 秒 |

宇宙レベル比較 2,150 組、型の先頭の照合 1,150 組、規則選択 125 組の異なる問い合わせ計 3,425 組を別実装で再計算し、不一致は0件でした。対応する19宣言には途中測定なしの追加検査を行いました。この19件は上記の宣言数に含まれます。

- `evidence/std.log` と `evidence/std-native.log` に全件検査の結果を保存しました。`evidence/std.jsonl` はキャッシュで重複を除いた問い合わせ、`evidence/audit.log` は独立照合の結果です。
- `evidence/negative.log` は正負の対照試験です。時からナノ秒への換算係数を3,600,000,000,000から1だけ増やした入力、および 6 × 7 = 3 × 14 の14を15に変えた入力を、両経路が型エラーで拒否しました。元の入力はすべて受理しました。
- `evidence/regression-std.log` は従来の回帰試験と Std 用試験、`evidence/input.log` は Lean での再生成との一致を記録しています。探索用の旧実験結果は前版から引き継いでいます。

## 再実行

Linux、Python 3.12、QDK 1.35.0、GNU Make、OpenMP 対応 g++、GMP で実行しました。Lean 4.36.0 の leanexport を PATH に通し、リポジトリのルートで実行します。Debian / Ubuntu の例です。

```sh
sudo apt-get install python3 python3-venv make g++ libgmp-dev
python3 -m venv .venv
. .venv/bin/activate
python -m pip install -r requirements.txt
make inputs
make std
```

`make std` は `python check.py --std` を呼び出します。入力、スレッド数、ログを指定する場合は以下のように実行します。`--trace` は新規ファイルのみ受け付けます。

```sh
python check.py --std -j 4 --trace run.jsonl Std.ndjson
python audit.py run.jsonl
python check.py --std --backend native -j 3 Std.ndjson
make test-std
```

`--std` は宣言の名称、種別、順序と、信頼するプリミティブや帰納型、計算規則の構造を照合してから全件を型検査します。通常の証明項は入力ハッシュによる照合の対象外です。オプションを付けない場合は前版と同じく Init の検査になります。`--fragment` は照合を省く部分入力用です。

## 入力

既存の Std.json は NDJSON 形式でした。Lean 4.36.0 で独立に実行した `leanexport Std` の出力とファイル全体の SHA-256 が一致しました。大容量の入力は Git の管理対象から外しています。`make inputs` は不足している Init と Std のファイルを生成し、両方の SHA-256 を `inputs.sha256` と照合します。個別に生成する場合は `make init.ndjson` または `make Std.ndjson` を使います。

| 項目 | 値 |
|---|---|
| Lean コミット | 611c117bfaf7b7ae1cfcf246ce6fba31e8f509e9 |
| 形式 | lean4export 3.1.0 |
| SHA-256 | f627086825ed65eb074acea582c1b72425ce1ec8d2e82afc77c46e177494101d |
| ファイル | 557,816,663 バイト、10,123,010 行 |
| 式の数 | 9,467,771 |
| 宣言の数 | 99,306（定理 68,728、定義 26,532、opaque 337、公理 4、Quot 関連 4、帰納型 1,022、構成子 1,653、再帰子 1,026） |
| 再帰子の計算規則 | 1,660 |

入力を再生成する場合は、Lean 4.36.0 の bin ディレクトリに PATH を通して以下を実行します。

```sh
leanexport Std > regenerated.ndjson
sha256sum Std.ndjson regenerated.ndjson
```

## 前版で停止した2か所

- 2,035,582 行目の `Std.Time.Nanosecond.Offset.ofHours._proof_1` の検査で、積の引数を先に比較すると巨大な展開が発生しました。`src/Equality.qs` の `SameProduct` は、両辺が完全適用された `HMul.hMul` の場合に通常の簡約を使って積を観測します。自然数、非負整数、負整数を区別し、同種で大きさが等しいと確認できたときに成功します。判定できない場合や不一致の場合には従来の比較へ進みます。既存の Lean-NbE-Std の比較順序を参考にしました。
- 3,645,421 行目の `Std.Tactic.BVDecide.BVExpr.bitblast.goCache_Inv_of_Inv._mutual` では、単独の古典実行で共有後のノード数が11,364,552に達しました。`native.cpp` の宣言ごとの上限を600万から1,600万へ引き上げました。全体を再実行するときも同じ上限を全宣言に適用します。
- 旧版は上限超過を REJECT と表示しました。今回の CLI は検査中の budget エラーを INCONCLUSIVE（終了値3）として区別します。古いログは `evidence/before.log` と `evidence/before-bv.log` です。

## 検査の範囲

Q# で記述した型検査関数を専用の変換器で C++ に変換して実行します。quantum 経路では宇宙レベルの比較、型の先頭の照合、規則選択に QDK 上でシミュレートした量子回路の結果を使います。同じ問い合わせへの結果は当該実行中に再利用します。自由変数の計算や整数演算には、QIR を計算基底に制限したシミュレーションを使用します。全体の制御と記憶域は古典処理です。実機上の計測や、全宣言を同時に扱う単一回路の実験は含みません。

native 経路は同じ型検査規則を古典的に実行します。2経路の一致は Lean 公式カーネルとの同値性の証明を与えません。帰納型の厳密正値性と再帰子生成の独立検証は未実装です。公理は型を調べた上で仮定として使います。詳細は [HYBRID.md](HYBRID.md)、前版の証明探索実験は [ORACLE.md](ORACLE.md) を参照してください。Lean 由来の入力のライセンスは LICENSE-Lean に収録しています。
