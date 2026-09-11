COMMANDS=	common armor backends in ls out recv rm send

.PHONY: all $(COMMANDS)
all: $(COMMANDS)

$(COMMANDS):
	$(MAKE) -C $@

.PHONY: clean install
install clean:
	for c in $(COMMANDS); do $(MAKE) -C $$c $@; done
