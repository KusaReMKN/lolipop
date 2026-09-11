# デモ動画の生成に使う道具一式。
# これらを手元に入れなくても済むよう、コンテナに閉じ込めている。
FROM debian:bookworm-slim
RUN apt-get update \
	&& apt-get install -y --no-install-recommends \
		qrencode zbar-tools minimodem ffmpeg \
		fonts-noto-cjk fonts-dejavu-core \
	&& rm -rf /var/lib/apt/lists/*
