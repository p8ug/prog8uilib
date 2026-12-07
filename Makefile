#
# Makefile for uilib, a Prog8 text user interface library, and its demo.
#
# The library is in src/: uilib.p8 is portable, and each target's own
# code is in src/<target>/uilib_platform.p8.  p8lib reads p8lib.toml to
# give the -srcdirs of each target.
#
# Make targets:
# all:          builds the demo for every machine in TARGETS
# check:        a syntax check of every machine, without building
# check-<t>:    a syntax check of one machine
# emu-<t>:      builds the demo for one machine and runs it in an emulator
# disk:         a C64 disk image with the C64 demo
# clean:        removes everything in build/
#

# Cross-platform commands
ifeq ($(OS),Windows_NT)
    CP = copy
    RM = del /Q
    MD = mkdir
    SEP = \\
else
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

.DEFAULT_GOAL := all

P8LIB	?= p8lib
PCC	?= p8c
PCCARGS	?= -asmlist

# The machines, by the name of their directory in src/.
TARGETS := c64 cx16 c128 pet32 vic20 plus4 mega65 f256

# The compiler's -target, where it is not the directory's name.
# The VIC-20 demo needs the 8 KB expansion.
PTARGET_vic20 := vic20plus8

get_ptarget = $(if $(PTARGET_$(1)),$(PTARGET_$(1)),$(1))

# The file name extension, where it is not prg.
EXT_f256 := pgz

get_ext = $(if $(EXT_$(1)),$(EXT_$(1)),prg)

# The demo, and the library it uses.
MAIN	= demo/main.p8
SRCS	= $(MAIN) $(wildcard src/*.p8 src/cbm/*.p8)

# A build, a check and a variable for the output file, for each machine.
define DEFINE_TARGET
$(1)_SRCDIRS := $$(shell $$(P8LIB) srcdirs -target $(call get_ptarget,$(1)) --own)
ifeq ($$(strip $$($(1)_SRCDIRS)),)
$$(error Failed to resolve $(1) source directories using $$(P8LIB))
endif
PROG_$(1) := build/uilib-$(1).$(call get_ext,$(1))
PROGS += $$(PROG_$(1))

$$(PROG_$(1)): $$(SRCS) src/$(1)/uilib_platform.p8 | build
	$$(PCC) -srcdirs $$($(1)_SRCDIRS) -target $(call get_ptarget,$(1)) $$(PCCARGS) -o $$@ $$<

check-$(1):
	$$(PCC) -check -srcdirs $$($(1)_SRCDIRS) -target $(call get_ptarget,$(1)) $$(MAIN)
endef

PROGS :=
$(foreach t,$(TARGETS),$(eval $(call DEFINE_TARGET,$(t))))

.PHONY: all check clean disk $(addprefix check-,$(TARGETS)) $(addprefix emu-,$(TARGETS)) push-to-c64u

all: $(PROGS)

check: $(addprefix check-,$(TARGETS))

build:
	$(MD) build

clean:
	$(RM) build$(SEP)*

disk: $(PROG_c64)
	c1541 -format $(DISKNAME),52 $(DISKTYPE) $(DISK)
	c1541 -attach $(DISK) -write $(PROG_c64) uilib-c64,p

emu-c64:	$(PROG_c64)
	$(EMU) -autostartprgmode 1 $<

emu-cx16:	$(PROG_cx16)
	x16emu -scale 2 -run -prg $<

emu-pet32:	$(PROG_pet32)
	xpet -model 4032 -autostartprgmode 1 $<

emu-c128:	$(PROG_c128)
	x128 -autostartprgmode 1 $<

emu-vic20:	$(PROG_vic20)
	xvic -model vic20ntsc -memory 8k -autostartprgmode 1 $<

emu-plus4:	$(PROG_plus4)
	xplus4 -default -model plus4ntsc -autostartprgmode 1 $<

emu-mega65:	$(PROG_mega65)
	xmega65 -model 5 -besure -videostd 1 -prgmode 65 -prg $<

emu-f256:	$(PROG_f256)
	env MTOOLSRC=../f256/mtools.rc mcopy -n -o $< p:uilib.pgz
	(cd ../f256 && ./f256 f256k -sound none -window -resolution 1440x900 -harddisk ./sdcard.img)

push-to-c64u:	$(PROG_c64)
	c64u runners run-prg-upload $<

#
# end-of-file
#
