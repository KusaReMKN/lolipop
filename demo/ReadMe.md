# デモ

電子メールを物理層として IP 疎通を実演します。

一台の計算機の中に、互いに隔離された二つのノード **a** と **b** を立てます。
二つのノードの間に経路はなく、電子メールだけが両者を繋ぎます。
その上で **ping** を通します。

```console
$ make
$ demo/mail-demo.sh
--- Mailpit を起動します
--- Mailpit: http://127.0.0.1:8025 (web UI でメールを覗けます)
--- 郵便局とノードを起動します
--- a から b へ ping を 3 回

[a] post0 = 192.0.2.1
[b] post0 = 192.0.2.2
[a] send post0.01M28E97WS55VZ284KPQK24F1A
[postman] a -> b@example.com
[postman] b@example.com -> b
[b] recv 5Bimkx6R9ewiz8ovVRtPXL.eml
[b] send post0.01M28E99RZBQ0G5WT331KGA9MT
[postman] b -> a@example.com
[postman] a@example.com -> a
[a] recv 6JqhyhABwNC1mmF1ehYNNS.eml
PING 192.0.2.2 (192.0.2.2) 56(84) bytes of data.
64 bytes from 192.0.2.2: icmp_seq=1 ttl=64 time=4131 ms
64 bytes from 192.0.2.2: icmp_seq=2 ttl=64 time=4953 ms
```

![電子メールを物理層として ping を通す](lollipop-mail.gif)

必要なものは **docker**、**python3**、**unshare** だけです。
特権は要りません。

実行中に <http://127.0.0.1:8025> を開くと、Mailpit の web UI で実際にやり取りされているメールを覗けます。
本文には ASCII armor がそのまま書かれています。
録画する場合、この画面を並べておくと何が起きているのかが判りやすくなります。

## 構成

```
      [ ノード a ]                                   [ ノード b ]
   192.0.2.1 / post0                               192.0.2.2 / post0
         |                                                |
   lollipop send -b mail                          lollipop recv -b mail
         |                                                |
      outbox/                                          inbox/
         |                                                |
         +---------> postman.py ---- SMTP ----> Mailpit ---+
```

| ファイル | 役割 |
| --- | --- |
| **mail-demo.sh** | 入口。Mailpit を起動し、二つのノードを立てて ping を通す |
| **node.sh** | 名前空間の中で動くノード。lollipopd を起動し、送受信を繰り返す |
| **postman.py** | 郵便局。outbox のメールを SMTP で送り、届いたものを inbox へ配る |
| **sendmail.sh** | sendmail(8) の代わり。メッセージを outbox へ積む |

### なぜ名前空間を使うのか

スプールディレクトリと UNIX ソケットのパスはコンパイル時に決まっているため、一台で二つのノードを動かすと衝突します。
また、TUN デバイスを作るには特権が要ります。

`unshare -rnm` でノードごとに user, network, mount の名前空間を作り、その中で

- **/run** に tmpfs を被せて UNIX ソケットを分離する
- **/var/spool** にノード専用のディレクトリを束ねてスプールを分離する

ことで、特権なしに二つのノードを同居させています。
束ねた先はホストからも見えるので、`ls` でスプールの様子を観察できます。

### なぜ郵便局を挟むのか

ノードは自分の network 名前空間に閉じており、ホスト側の SMTP サーバには直接届きません。
そこで **sendmail.sh** がメッセージを outbox へ積み、ホスト側の **postman.py** が実際の SMTP 配送を担います。

これは実際の系での sendmail(8) の位置付けと同じです。
**mail** バックエンドが組み立てたメッセージは、そのまま SMTP に流れています。

## 動画

上の GIF をはじめ、各バックエンドのデモ動画は [movie/](movie/) で作っています。
録画のために Mailpit のメールを消さずに残すには、環境変数 `LOLLIPOP_KEEP_MAIL` を指定します。
