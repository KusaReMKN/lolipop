BACKENDS=	base64 qr audio mail

PREFIX=	/usr/local
SPOOL=	/var/spool
LIBEXEC=	$(PREFIX)/libexec/lollipop

.PHONY: all
all:

.PHONY: clean
clean:

.PHONY: install
install:
	mkdir -p $(LIBEXEC)/backends
	install $(BACKENDS) $(LIBEXEC)/backends/.
