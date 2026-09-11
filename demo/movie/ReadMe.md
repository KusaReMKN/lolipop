# デモ動画の作り方

`demo/` に置いてある GIF を作り直すための一式です。

```console
$ demo/movie/make.sh              # 五本とも
$ demo/movie/make.sh qr audio     # 選んで作る
```

必要なものは **docker**、**python3**（Pillow）、**unshare**、**curl** だけです。
特権は要りません。
`qrencode`、`zbar-tools`、`minimodem`、`ffmpeg` は手元に入れる必要がありません。
[Dockerfile](Dockerfile) から作るコンテナに入っており、[tools/](tools/) の薄い包みを通して呼ばれます。

## 映っているものはすべて実物です

作り物の画面を描いているのではなく、実際に動かした結果を並べています。

| 素材 | どう作っているか |
| --- | --- |
| パケット | [capture-packet.sh](capture-packet.sh) が名前空間の中に **lollipopd** を立てて `ping` を打ち、スプールに現れた ICMP echo request をそのまま取り出す |
| ASCII armor | そのパケットを `lollipop armor` に通したもの。動画に出る長さと CRC は実際の値 |
| QR コード | `qrencode` が書き出した PNG。読み取りの結果も `zbarimg` の実際の出力 |
| 音 | `minimodem` で変調し、`ffmpeg` で Opus を通してから復調したもの。動画の音声はその音そのもの |
| 背景音 | [noise.sh](noise.sh) が `ffmpeg` で合成した雑踏。実録を使う場合は `LOLLIPOP_NOISE_FILE` で渡す |
| Mailpit の画面 | [record-mail.sh](record-mail.sh) が `demo/mail-demo.sh` を走らせながら、headless Chrome で撮ったもの |

各段階で復元したパケットがもとと一致することを `cmp` で確かめており、
一致しなければ `make.sh` はそこで止まります。

## 書体

見出しと端末の行に和文を使うため、次の順に探します。

1. 環境変数 `LOLLIPOP_FONT_JP` / `LOLLIPOP_FONT_MONO_JP` / `LOLLIPOP_FONT_MONO`
2. `demo/movie/.fonts/`（`make.sh` がコンテナから取り出したもの）
3. `/usr/share/fonts/` の Noto Sans CJK
4. `/mnt/c/Windows/Fonts/` の游ゴシックなど（WSL でのみ見つかります）

手元に和文の書体が無くても、`make.sh` がコンテナから Noto Sans CJK を
取り出すので、そのまま作れます。

## ファイル

| ファイル | 役割 |
| --- | --- |
| **make.sh** | 入口。素材を作り、`facts.json` に書き出し、動画を作る |
| **capture-packet.sh** | 本物の ICMP echo request を一つ捕まえる |
| **record-mail.sh** | メールのデモを走らせながら端末と Mailpit を記録する |
| **common.py** | フレームの組み立てと mp4 / GIF への変換 |
| **base64_movie.py** 他 | バックエンドごとの筋書き |
| **noise.sh** | 雑踏を模した背景音を作る |
| **opus-results.txt** | 変調周波数と Opus のビットレートごとの復調成功数 |
| **noise-results.txt** | 信号対雑音比ごとの復調成功数 |

`opus-results.txt` は音の動画に表として映ります。
これは五通のパケットをビットレートを変えながら通した実測で、
既定の変調周波数を 600/2400 Hz に採っている理由にあたります。
測り直すには [measure-opus.sh](measure-opus.sh) を実行します。

`noise-results.txt` も同じく雑音の動画に映ります。
測り直すには [measure-noise.sh](measure-noise.sh) を実行します。
実際の録音で測るには `-f` で渡してください。

背景音を合成しているのは、実際の録音には出典と利用条件がついて回り、
それをこのリポジトリが負うことになるためです。
また `make.sh` が外から何も取りに行かずに済みます。
声の帯域に絞った桃色雑音を、揺らぎの周期を変えながら何本も重ねたもので、
人の話し声が混じり合った唸りに似せています。

## 動画を変える

| 環境変数 | 効き目 |
| --- | --- |
| `LOLLIPOP_MOVIE_SNR` | 雑音の動画の信号対雑音比（既定では 10 dB） |
| `LOLLIPOP_MOVIE_BITRATE` | 通す Opus のビットレート（既定では 24k） |
| `LOLLIPOP_NOISE_FILE` | 合成せずに使う背景音 |
| `LOLLIPOP_MOVIE_WORK` | 中間生成物を置く場所 |

## 中間生成物

`make.sh` は `demo/movie/work/` に素材と mp4 を残します。
GIF だけが `demo/` に写されます。
音の入った mp4 が要る場合は `work/lollipop-audio.mp4` と
`work/lollipop-noise.mp4` を使ってください。
