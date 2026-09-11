# LoLLIPoP: Lots of Latency Letter IP over Post

物理的な郵便物を用いて IP データグラムをカプセル化し、既存の郵便システムを利用してエンドツーエンドの通信を実現する手段を提供します。

> [!CAUTION]
> このプログラムにはセキュリティ上の問題があります。
> 正しくない使い方をすると、意図しないファイルを破壊したり、システムを危険に晒すことにつながります。

## これはなに？

LoLLIPoP は、郵便システムの通用する範囲を一つのデータリンクと見做し、封書やはがきなどの物理的な郵便物を用いて IP データグラムをエンドツーエンドで配送する、耐遅延性を有するネットワークプロトコルです。
LoLLIPoP を利用することで、有線接続や情報通信機器を利用できないような劣悪な環境下であっても、IP 等を用いた通信を実現できます。

## 環境

少なくとも次の環境で動作を確認しています。
TUN/TAP デバイスを利用できる必要があります。

```console
$ uname -a
Linux iyokan.local.kusaremkn.com 6.14.0-33-generic #33~24.04.1-Ubuntu SMP PREEMPT_DYNAMIC Fri Sep 19 17:02:30 UTC 2 x86_64 x86_64 x86_64 GNU/Linux
$ cat /etc/os-release 
PRETTY_NAME="Ubuntu 24.04.3 LTS"
NAME="Ubuntu"
VERSION_ID="24.04"
VERSION="24.04.3 LTS (Noble Numbat)"
VERSION_CODENAME=noble
ID=ubuntu
ID_LIKE=debian
HOME_URL="https://www.ubuntu.com/"
SUPPORT_URL="https://help.ubuntu.com/"
BUG_REPORT_URL="https://bugs.launchpad.net/ubuntu/"
PRIVACY_POLICY_URL="https://www.ubuntu.com/legal/terms-and-policies/privacy-policy"
UBUNTU_CODENAME=noble
LOGO=ubuntu-logo
$ modinfo tun
name:           tun
filename:       (builtin)
alias:          devname:net/tun
alias:          char-major-10-200
license:        GPL
file:           drivers/net/tun
author:         (C) 1999-2004 Max Krasnyansky <maxk@qualcomm.com>
description:    Universal TUN/TAP device driver
```

## コンパイル

コマンド `make` を実行すると一連のプログラムがビルドされます。
ディレクトリ **lollipopd** 及び **lollipop** 配下の各ディレクトリに実行ファイルが出現します。

```console
$ make
```

## インストール

まず、以下のディレクトリを作成する必要があります。

- /var/spool/lollipop/waiting/
- /var/spool/lollipop/sending/
- /var/spool/lollipop/sent/
- /var/spool/lollipop/removed/

その上で、各種実行ファイルを適切なパス（例えば、**/usr/local/sbin/**）にインストールします。
バックエンド（後述）は **/usr/local/libexec/lollipop/backends/** にインストールされます。

## 使い方

まず、**lollipopd** を起動して仮想ネットワークインタフェースを生成します。
オプション **-i** を利用してインタフェース名を指定できます（デフォルトでは *post0* です）。

> [!NOTE]
> **lollipopd** はまるで daemon のような名前をしていますが、今のところ daemonise しません。
> この挙動は後のバージョンで修正されます。

生成されたネットワークインタフェースを有効にします。
現代的な Linux 環境であれば、次のように実行します。
また、DHCP を利用しないのであれば、静的にアドレスを割当てることもできます。
必要に応じてブロードキャストアドレスを指定することできます。

```console
# ip link set post0 up
# ip address add dev post0 192.0.2.57/24 broadcast 10.10.10.255
```

## パケットの送受信

### パケットの入力（受信）

パケットを入力するには、**lollipop in** を利用します。
**lollipop in** は標準入力からパケットデータを読み込み、そのネットワークインタフェースから入力します。
オプション **-i** を利用してインタフェース名を指定できます（デフォルトでは *post0* です）。

入力されるパケットは次の形式のバイナリである必要があります。

1. 16 bit のフラグ情報
2. 16 bit のプロトコル識別子
3. L3 データグラムの本体

郵便物に base64 でエンコードされたパケットデータが記載されている場合、次のように実行してパケットを入力できます。

```console
# base64 -d | lollipop in
```

### パケットの出力（送信）

生成されたパケットがあれば、**lollipop ls** で確認できます。
**lollipop ls** はパケットの識別子の一覧を表示します。

生成されたパケットを出力するには、**lollipop out** を利用します。
**lollipop out** は引数で指定された識別子をもつパケットを標準出力に書き出します。

郵便物に印刷するためにパケットを base64 にエンコードする場合、次のようにしてパケットを出力できます。

```console
# lollipop out hogehoge | base64
```

## 搬送手段（バックエンド）

パケットを実際に運ぶ手段は、郵便物への印刷に限りません。
**lollipop send** 及び **lollipop recv** は、搬送手段を実装した**バックエンド**を呼び出してパケットを送受信します。

利用できるバックエンドは **lollipop send -l** で確認できます。

```console
# lollipop send -l
audio       音響カプラ (FSK) でパケットを運ぶ
base64      ASCII armor テキストを標準入出力で読み書きする
mail        電子メールの本文でパケットを運ぶ
qr          QR コードを印刷・読み取りしてパケットを運ぶ
```

| バックエンド | 搬送手段 | 必要なもの |
| --- | --- | --- |
| **base64** | ASCII armor テキストの標準入出力（デフォルト） | なし |
| **qr** | QR コードの印刷とスキャン、UVC カメラでの読み取り | qrencode, zbar-tools |
| **audio** | 音響カプラ（FSK）。電話・録音・ボイスチャット | minimodem |
| **mail** | 電子メールの本文 | sendmail |

バックエンドが搬送に失敗した場合、パケットは送信済としてマークされず、送信待ちのまま残ります。
別の搬送手段で送り直すことができます。

### パケットの送信

送信するパケットの識別子を指定します。
オプション **-b** でバックエンドを指定できます（デフォルトでは *base64* です）。
識別子より後ろの引数は、バックエンドにそのまま引き渡されます。

```console
# lollipop send hogehoge >letter.txt
# lollipop send -b qr hogehoge -o letter
# lollipop send -b mail hogehoge -t alice@example.com
```

### パケットの受信

オプション **-i** で入力先のインタフェース名を指定できます（デフォルトでは *post0* です）。

```console
# lollipop recv <letter.txt
# lollipop recv -b qr -- letter-01.png letter-02.png
# lollipop recv -b qr                        # /dev/video0 から読み取る
```

QR コードをカメラで受信する場合、印刷物を順にかざしていくと、必要なシンボルが揃った時点で読み取りを終えます。
シンボルの順序は問いません。

### ASCII armor

バックエンドが運ぶのは、**lollipop armor** が生成する次の形式のテキストです。

```
-----BEGIN LOLLIPOP PACKET-----
V=1 L=84 C=1234567890
gAAACAAAAEUAAABQQAA...
-----END LOLLIPOP PACKET-----
```

header 行はパケットのバイト数と CRC を持ち、復号時に検査されます。
これにより、郵便物からの転記ミスや、復調・読み取りの失敗を検出できます。
また marker の外側は無視されるため、挨拶文の中に埋め込んでも、電子メールの header ごと流し込んでも構いません。

### 新しい搬送手段への対応

バックエンドは `describe`、`encode`、`decode` の三つの動詞を受け付ける実行ファイルです。
これを **/usr/local/libexec/lollipop/backends/** に置くだけで、新しい搬送手段に対応できます。

```sh
#! /bin/sh

case "$1" in
describe)
	echo 'ファイルにパケットを書き出す'
	;;
encode)
	cat >"/var/tmp/$LOLLIPOP_IDENTIFIER"
	;;
decode)
	cat "$2"
	;;
esac
```

詳細は **lollipop-backends(7)** を参照してください。

## デモ

各バックエンドが実際にパケットを運んでいる様子です。
いずれも実際の実行を記録したものであり、映っている識別子も CRC も QR コードも音も実物です。
作り直すには [demo/movie/make.sh](demo/movie/make.sh) を実行します。

### 郵便物に印刷したテキスト

ASCII armor をそのまま紙に印刷して投函し、届いた側が書き写します。
転記を誤れば CRC が合いません。

![郵便物に印刷したテキストで IP パケットを運ぶ](demo/lollipop-base64.gif)

### QR コード

ICMP echo request を複数の QR コードに分けて印刷し、読み取って復元します。
シンボルの順序は問わず、必要なだけ揃った時点で読み取りを終えます。

![QR コードで IP パケットを運ぶ](demo/lollipop-qr.gif)

### 音響カプラ

ASCII armor を FSK に変調し、ボイスチャットと同じ Opus 24kbps を通してから復調します。
音の入った動画は `demo/movie/work/lollipop-audio.mp4` に出ます。

![音でも IP パケットを運ぶ](demo/lollipop-audio.gif)

変調周波数の既定値が **600/2400 Hz** と、`minimodem` の Bell 103（1070/1270 Hz）から離れているのは、
間隔の狭い二つの音が低いビットレートの Opus で潰れるためです。
五通のパケットで測った復調成功数は次の通りです。

| mark/space | 12k | 16k | 24k | 32k | 48k | 64k |
| --- | --- | --- | --- | --- | --- | --- |
| 1070/1270 | 0/5 | 0/5 | 0/5 | 5/5 | 5/5 | 5/5 |
| **600/2400** | 4/5 | 5/5 | 5/5 | 5/5 | 5/5 | 5/5 |

測り直すには [demo/movie/measure-opus.sh](demo/movie/measure-opus.sh) を実行します。

### 雑音への耐性

雑踏の中で音を鳴らす、あるいはボイスチャットに他の音が混じる状況を想定して、背景音を被せた場合の様子です。

![雑踏の中でも IP パケットを運ぶ](demo/lollipop-noise.gif)

背景音は [demo/movie/noise.sh](demo/movie/noise.sh) が **ffmpeg** で合成したもので、声の帯域に絞った桃色雑音を揺らぎの周期を変えながら重ね、人の話し声が混じり合った唸りに似せています。
実際の録音を使う場合は `-f` で渡してください。

```console
$ demo/movie/measure-noise.sh -f crowd.wav
```

信号対雑音比を変えながら五通のパケットで測った復調成功数は次の通りです。

| SNR | 20dB | 10dB | 5dB | 3dB | 0dB |
| --- | --- | --- | --- | --- | --- |
| そのまま | 5/5 | 5/5 | 5/5 | 0/5 | 0/5 |
| Opus 24kbps | 5/5 | 5/5 | 2/5 | 0/5 | 0/5 |

5 dB を下回ると崖のように復調できなくなります。
FSK は二つの音のどちらが強いかだけを見るため、雑音がその判別を覆すところまで来ると一気に崩れます。
裏を返せば、それより上では平然と通ります。

### 電子メール

一台の計算機の中に、互いに隔離された二つのノード **a** と **b** を立てます。
二つのノードの間に経路はなく、電子メールだけが両者を繋ぎます。
その上で **ping** を通します。
特権は要りません。

```console
$ demo/mail-demo.sh
64 bytes from 192.0.2.2: icmp_seq=1 ttl=64 time=4162 ms
```

![電子メールを物理層として ping を通す](demo/lollipop-mail.gif)

詳細は [demo/ReadMe.md](demo/ReadMe.md) を参照してください。

## スペシャルサンクス

- SHINTRANET-Lab [信濃 眞伊](https://github.com/Mai-Shinano): 発案者
- SCRWNLNET [佐伯 真紘](https://github.com/scrwnl): 命名者
