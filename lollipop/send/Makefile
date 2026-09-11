TARGET=	lollipop-send

PREFIX=	/usr/local
SPOOL=	/var/spool
LIBEXEC=	$(PREFIX)/libexec/lollipop

.PHONY: all
all: $(TARGET)

$(TARGET): $(TARGET).sh
	sed -e 's|@BACKENDDIR@|$(LIBEXEC)/backends|g' $< >$@
	chmod a+x $@

.PHONY: clean
clean:
	$(RM) $(TARGET)

.PHONY: install
install: $(TARGET)
	install $(TARGET) $(PREFIX)/sbin/.
