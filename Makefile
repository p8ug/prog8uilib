#
# Simple Makefile for a Prog8 program.
#

# Cross-platform commands
ifeq ($(OS),Windows_NT)
    CLEAN = del /Q build\*
    CP = copy
    RM = del /Q
    MD = mkdir
    SEP = \\
else
    CLEAN = rm -f build/*
    CP = cp -p
    RM = rm -f
    MD = mkdir -p
    SEP = /
endif

# disk image settings
DISKTYPE=d64
DISKNAME=uilib
DISK=build/$(DISKNAME).$(DISKTYPE)

# Emulator settings
EMU_CMD=x64sc
EMU_BASE=-default -keymap 1 -model ntsc
EMU_DISK08=-8 $(DISK) -drive8type 1542
#EMU_DISK10=-fs10 build -device10 1 -iecdevice10 -virtualdev10
EMU_DISK10=
EMU_CART=
EMU_DISK=$(EMU_DISK08) $(EMU_DISK10)
EMU_DOS=
EMU_KERNAL=
EMU_REUSIZE=512
EMU_REU=-reu -reusize $(EMU_REUSIZE)
EMU=$(EMU_CMD) $(EMU_BASE) $(EMU_KERNAL) $(EMU_DISK) $(EMU_DOS) $(EMU_REU)

PCC=prog8c
PCCARGSC64=-srcdirs src:src$(SEP)c64:input/src:input/src/c64 -asmlist -target c64 -out build
PCCARGSX16=-srcdirs src:src$(SEP)cx16 -asmlist -target cx16 -out build
PCCARGSP32=-srcdirs src:src$(SEP)pet32 -asmlist -target pet32 -out build
PCCARGS128=-srcdirs src:src$(SEP)c128 -asmlist -target c128 -out build
PCCARGSVIC=-srcdirs src:src$(SEP)vic20 -asmlist -target config$(SEP)vic20plus8.properties -out build
PCCARGS264=-srcdirs src:src$(SEP)plus4 -asmlist -target config$(SEP)plus4.properties -out build
PCCARGSM65=-srcdirs src:src$(SEP)mega65 -asmlist -target config$(SEP)mega65.properties -out build
PCCARGSF256=-srcdirs src:src$(SEP)f256 -asmlist -target config$(SEP)f256.properties -out build

PROGS	= build/uilib-c64.prg build/uilib-cx16.prg build/uilib-pet32.prg build/uilib-c128.prg build/uilib-vic20.prg build/uilib-plus4.prg build/uilib-mega65.prg

SRCS	= src/main.p8

all: build $(PROGS)

build:
	$(MD) build

build/uilib-c64.prg: $(SRCS) src/c64/uilib_platform.p8
	$(PCC) $(PCCARGSC64) $<
	mv build/main.prg build/uilib-c64.prg

build/uilib-cx16.prg: $(SRCS) src/cx16/uilib_platform.p8
	$(PCC) $(PCCARGSX16) $<
	mv build/main.prg build/uilib-cx16.prg

build/uilib-pet32.prg: $(SRCS) src/pet32/uilib_platform.p8
	$(PCC) $(PCCARGSP32) $<
	mv build/main.prg build/uilib-pet32.prg

build/uilib-c128.prg: $(SRCS) src/c128/uilib_platform.p8
	$(PCC) $(PCCARGS128) $<
	mv build/main.prg build/uilib-c128.prg

build/uilib-vic20.prg: $(SRCS) src/vic20/uilib_platform.p8
	$(PCC) $(PCCARGSVIC) $<
	mv build/main.prg build/uilib-vic20.prg

build/uilib-plus4.prg: $(SRCS) src/plus4/uilib_platform.p8
	$(PCC) $(PCCARGS264) $<
	mv build/main.prg build/uilib-plus4.prg

build/uilib-mega65.prg: $(SRCS) src/mega65/uilib_platform.p8
	$(PCC) $(PCCARGSM65) $<
	mv build/main.prg build/uilib-mega65.prg

build/uilib-f256.pgz: src/main.p8 src/main.p8 src/f256/uilib_platform.p8
	$(PCC) $(PCCARGSF256) $<
	mv build/main.bin build/uilib-f256.pgz

clean:
	$(RM) build$(SEP)*

disk:
	c1541 -format $(DISKNAME),52 $(DISKTYPE) $(DISK)
	c1541 -attach $(DISK) -write build/uilib-c64.prg uilib-c64,p

emu-c64:	build/uilib-c64.prg
	$(EMU) -autostartprgmode 1 build/uilib-c64.prg

emu-cx16:	build/uilib-cx16.prg
	x16emu -scale 2 -run -prg build/uilib-cx16.prg

emu-pet32:	build/uilib-pet32.prg
	xpet -model 4032 -autostartprgmode 1 build/uilib-pet32.prg

emu-c128:	build/uilib-c128.prg
	x128 -autostartprgmode 1 build/uilib-c128.prg

emu-vic20:	build/uilib-vic20.prg
	xvic -model vic20ntsc -memory 8k -autostartprgmode 1 build/uilib-vic20.prg

emu-plus4:	build/uilib-plus4.prg
	xplus4 -default -model plus4ntsc -autostartprgmode 1 build/uilib-plus4.prg

emu-mega65:	build/uilib-mega65.prg
	xmega65 -model 5 -besure -videostd 1 -prgmode 65 -prg build/uilib-mega65.prg

emu-f256:	build/uilib-f256.pgz
	env MTOOLSRC=../f256/mtools.rc mcopy -n -o build/uilib-f256.pgz p:uilib.pgz
	(cd ../f256 && ./f256 f256k -sound none -window -resolution 1440x900 -harddisk ./sdcard.img)

push-to-c64u:	build/uilib-c64.prg
	c64u runners run-prg-upload build/uilib-c64.prg
#
# end-of-file
#
