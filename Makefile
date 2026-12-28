#
# Makefile for uilib, a Prog8 text user interface library, and its demo.
#
# The library is in src/: uilib.p8 is portable, and each target's own
# code is in src/<target>/uilib_platform.p8.  p8lib reads p8lib.toml to
# give the -srcdirs of each target.
#
# The demos are in demo/, one program each: build/<demo>-<target>.prg.
#
# Make targets:
# all:          builds every demo for every machine in TARGETS
# check:        a syntax check of every demo on every machine
# check-<t>:    a syntax check of every demo on one machine
# emu-<t>:      builds a demo for one machine and runs it in an emulator;
#               DEMO=windows (or menus, the default) chooses the demo
# check-xmem:   a syntax check of the extended memory builds
# check-hl:     a syntax check of the editor demo with test/highlight's
#               highlighter (build/edit-c64hl.prg, build/edit-cx16hl.prg)
# emu-<t>reu:   the extended memory build of a demo (c64reu, c128reu), run
#               with an REU of EMU_REUSIZE KB
# disk:         a C64 disk image with the C64 demos
# test:         every script in test/ (test/<demo>.uictl) run against its
#               demo's C64 and C64 REU builds in VICE (tools/uictl.py)
# test-c64:     one demo's script in VICE (DEMO=edit ...); test-c64reu
#               its REU build; test-c64u on a C64 Ultimate (c64u);
#               test-mega65 in Xemu's MEGA65 (tools/m65test.sh),
#               test-mega65xmem its extended memory build
# test-m65:     every script against the MEGA65's builds in Xemu
# test-rp6502:  every script against the Picocomputer's builds in
#               rp6502-emu (tools/uictl.py rp6502)
# test-files:   the editor reading and writing files (line ends, the
#               character set) on the X16's testbench (tools/filetest.sh)
# test-term:    the terminal's cells read back on the X16's testbench
#               (tools/termtest.sh)
# bench-term:   the terminal's speed on the X16's testbench, in cycles
#               (tools/termbench.sh)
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
# VICE's positional keymap, for every VICE machine: C= is the host's left
# Control key and CTRL is Tab (VICE's own default for x128 swaps them)
VICE_KEYMAP=-keymap 1
EMU_BASE=-default $(VICE_KEYMAP) -model ntsc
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
# each build writes build/<name>.d, the files it was built from (p8c's
# -depfile), which the Makefile reads (-include build/*.d below)
DEPARGS	= -depfile $(basename $@).d

# The machines, by the name of their directory in src/.
TARGETS := c64 cx16 c128 pet32 vic20 plus4 mega65 f256 rp6502

# The compiler's -target, where it is not the directory's name.
# The VIC-20 demos need the 24 KB expansion (the menu demo is about 10 KB).
PTARGET_vic20 := vic20plus24
# The Plus/4's run with the ROMs switched out, in the RAM up to $fd00 (the
# library's plus4ram: with the plus4 target the ROMs are there from $8000).
PTARGET_plus4 := plus4ram

get_ptarget = $(if $(PTARGET_$(1)),$(PTARGET_$(1)),$(1))

# The file name extension, where it is not prg.
EXT_f256 := pgz
EXT_rp6502 := rp6502

get_ext = $(if $(EXT_$(1)),$(EXT_$(1)),prg)

# The demos, and the library they use.
DEMOS	:= windows menus keys edit lobby term
# Demos for one machine only (the C64's OSCII font demo).
EXTRA_DEMOS_c64 := osciiui
demos_for = $(DEMOS) $(EXTRA_DEMOS_$(1))
# The OSCII and editor demos have an overlay (the OSCII font then goes to
# the VIC-II's bank 2): only their REU builds keep it, the plain builds
# are one program.
PLAIN_ARGS_osciiui := -nooverlays
PLAIN_ARGS_edit := -nooverlays
# but the editor's X16 builds keep them, in the banked RAM: with the page
# store (the X16's store, src/store/cx16/) and xmem it fits in main
# memory only so (demo/edit-cx16/edit_overlays.p8).  The program is then
# in build/<build>.non, which its loader, the .prg, reads from the disk
# it was loaded from.
OVERLAY_BUILDS := edit-cx16 edit-cx16iso edit-cx16hl edit-f256
plain_args = $(if $(filter $(2)-$(1),$(OVERLAY_BUILDS)),,$(PLAIN_ARGS_$(2)))
# demo/<demo>-<t>, where there is one, comes first in the -srcdirs of the
# demo's build for that machine: the editor's MEGA65 build has its own
# uilib_features.p8 there (a smaller save stack, for room for its undo log),
# and its X16 builds (the ISO and highlight ones too) their own
# edit_overlays.p8
demo_srcdirs = $(if $(wildcard demo/$(2)-$(1)),$(CURDIR)/demo/$(2)-$(1):)
DEMO	?= menus
# What a build depends on besides its depfile's files (build/<name>.d):
# p8lib keeps each library in a directory of its commit, which does not
# change, so p8lib.lock stands for a library's new files; p8lib.toml gives
# the order of the source directories.  (Not the Makefile: after a change
# of the compiler's options, make -B.)
BUILDDEPS = p8lib.lock p8lib.toml

# A build of one demo for one machine.
define DEFINE_DEMO
build/$(2)-$(1).$(call get_ext,$(1)): demo/$(2).p8 $$(BUILDDEPS) | build
	$$(PCC) -srcdirs $$(call demo_srcdirs,$(1),$(2))$$($(1)_SRCDIRS) -target $(call get_ptarget,$(1)) $$(PCCARGS) $$(call plain_args,$(1),$(2)) $$(DEPARGS) -o $$@ $$<
PROGS += build/$(2)-$(1).$(call get_ext,$(1))
endef

# The demos' builds, a check and a variable for the output file (the
# demo DEMO), for each machine.
define DEFINE_TARGET
$(1)_SRCDIRS := $$(shell $$(P8LIB) srcdirs -target $(1) --own)
ifeq ($$(strip $$($(1)_SRCDIRS)),)
$$(error Failed to resolve $(1) source directories using $$(P8LIB))
endif
PROG_$(1) := build/$$(DEMO)-$(1).$(call get_ext,$(1))
$$(foreach d,$$(call demos_for,$(1)),$$(eval $$(call DEFINE_DEMO,$(1),$$(d))))

check-$(1):
	$$(foreach d,$$(call demos_for,$(1)),$$(PCC) -check -srcdirs $$(call demo_srcdirs,$(1),$$(d))$$($(1)_SRCDIRS) -target $(call get_ptarget,$(1)) demo/$$(d).p8 &&) true
endef

PROGS :=
$(foreach t,$(TARGETS),$(eval $(call DEFINE_TARGET,$(t))))

# The machines that also get an extended memory build of each demo,
# build/<demo>-<t>reu.prg (build/<demo>-mega65xmem.prg: the attic RAM):
# demo/xmem comes first in -srcdirs, so that its uilib_features.p8
# (USE_XMEM) is used instead of the library's.
XMEM_TARGETS := c64 c128 mega65
XMEM_NAME_mega65 := xmem
xmem_name = $(1)$(if $(XMEM_NAME_$(1)),$(XMEM_NAME_$(1)),reu)
# The MEGA65's are made with -nooverlays (its window at $a000 leaves 32 KB
# below it), but the editor's: with its page store and xmem's code it only
# fits in main memory with overlays, and has its own %overlay lines
# (demo/xmem/mega65/edit_overlays.p8, which p8analyze suggested: what runs
# once or for a command goes into the overlays, what runs for a key stays).
# Its overlays' file is edit-m65x.non: a name on the disk has 16 letters
# at most.
XMEM_ARGS_mega65 := -nooverlays
XMEM_ARGS_mega65_edit := -ovname edit-m65x.non
XMEM_SKIP_mega65 :=
xmem_args = $(if $(XMEM_ARGS_$(1)_$(2)),$(XMEM_ARGS_$(1)_$(2)),$(XMEM_ARGS_$(1)))
xmem_demos_for = $(filter-out $(XMEM_SKIP_$(1)),$(call demos_for,$(1)))
# demo/xmem/<t>, where there is one, comes before demo/xmem: the C128's
# keeps the gap buffer for the editor (its uilib_editstore.p8), and its REU
# builds are made with -nooverlays (the overlay window at $b000 would leave
# little room below it).
XMEM_SRCDIR := $(CURDIR)/demo/xmem
xmem_srcdirs = $(if $(wildcard demo/xmem/$(1)),$(CURDIR)/demo/xmem/$(1):)$(XMEM_SRCDIR)
XMEM_ARGS_c128 := -nooverlays

define DEFINE_XMEM_DEMO
build/$(2)-$(call xmem_name,$(1)).prg: demo/$(2).p8 $$(BUILDDEPS) | build
	$$(PCC) -srcdirs $$(call xmem_srcdirs,$(1)):$$($(1)_SRCDIRS) -target $(1) $$(PCCARGS) $$(call xmem_args,$(1),$(2)) $$(DEPARGS) -o $$@ $$<
PROGS += build/$(2)-$(call xmem_name,$(1)).prg
endef

$(foreach t,$(XMEM_TARGETS),$(foreach d,$(call xmem_demos_for,$(t)),$(eval $(call DEFINE_XMEM_DEMO,$(t),$(d)))))

check-xmem:
	$(foreach t,$(XMEM_TARGETS),$(foreach d,$(call xmem_demos_for,$(t)),$(PCC) -check -srcdirs $(call xmem_srcdirs,$(t)):$($(t)_SRCDIRS) -target $(t) demo/$(d).p8 &&)) true

# The Commander X16's ISO builds, build/<demo>-cx16iso.prg: the demos
# built with -encoding iso, so that their strings and uilib's are ISO and
# uilib.ISO is true (the screen in the ISO character set).
define DEFINE_ISO_DEMO
build/$(1)-cx16iso.prg: demo/$(1).p8 $$(BUILDDEPS) | build
	$$(PCC) -srcdirs $$(call demo_srcdirs,cx16,$(1))$$(cx16_SRCDIRS) -target cx16 -encoding iso $$(PCCARGS) $$(call plain_args,cx16iso,$(1)) $$(DEPARGS) -o $$@ $$<
PROGS += build/$(1)-cx16iso.prg
endef

$(foreach d,$(DEMOS),$(eval $(call DEFINE_ISO_DEMO,$(d))))

check-iso:
	$(foreach d,$(DEMOS),$(PCC) -check -srcdirs $(call demo_srcdirs,cx16,$(d))$(cx16_SRCDIRS) -target cx16 -encoding iso demo/$(d).p8 &&) true

# The editor demo with a highlighter: test/highlight's uilib_highlight.p8
# in front of the library's (which does nothing), build/edit-c64hl.prg and
# build/edit-cx16hl.prg (ISO, as nk's X16 build; with test/highlight/cx16's
# uilib_features.p8, without the line ends and the character set, to fit).
HL_SRCDIR := $(CURDIR)/test/highlight
build/edit-c64hl.prg: demo/edit.p8 $(BUILDDEPS) | build
	$(PCC) -srcdirs $(HL_SRCDIR):$(c64_SRCDIRS) -target c64 $(PCCARGS) $(PLAIN_ARGS_edit) $(DEPARGS) -o $@ $<
build/edit-cx16hl.prg: demo/edit.p8 $(BUILDDEPS) | build
	$(PCC) -srcdirs $(HL_SRCDIR)/cx16:$(CURDIR)/demo/edit-cx16:$(HL_SRCDIR):$(cx16_SRCDIRS) -target cx16 -encoding iso $(PCCARGS) $(call plain_args,cx16hl,edit) $(DEPARGS) -o $@ $<
PROGS += build/edit-c64hl.prg build/edit-cx16hl.prg

test-files:
	tools/filetest.sh

test-write:
	tools/writetest.sh

test-term:
	tools/termtest.sh

bench-term:
	tools/termbench.sh

check-hl:
	$(PCC) -check -srcdirs $(HL_SRCDIR):$(c64_SRCDIRS) -target c64 demo/edit.p8 && \
	$(PCC) -check -srcdirs $(HL_SRCDIR)/cx16:$(CURDIR)/demo/edit-cx16:$(HL_SRCDIR):$(cx16_SRCDIRS) -target cx16 -encoding iso demo/edit.p8

emu-cx16iso:	build/$(DEMO)-cx16iso.prg
	x16emu -scale 2 -fsroot build -run -prg $<

.PHONY: all check check-xmem check-iso check-hl test-files test-write test-term bench-term emu-cx16iso clean disk test test-plus4 test-f256 test-f256-one test-c64 test-c64reu test-c64u test-mega65 test-mega65xmem test-m65 test-rp6502 $(addprefix check-,$(TARGETS)) emu-c64reu emu-c128reu emu-mega65xmem $(addprefix emu-,$(TARGETS)) push-to-c64u

all: $(PROGS)

check: $(addprefix check-,$(TARGETS)) check-xmem check-iso check-hl

build:
	$(MD) build

clean:
	$(RM) build$(SEP)*

disk: $(foreach d,$(call demos_for,c64),build/$(d)-c64.prg)
	c1541 -format $(DISKNAME),52 $(DISKTYPE) $(DISK)
	$(foreach d,$(call demos_for,c64),c1541 -attach $(DISK) -write build/$(d)-c64.prg $(d) &&) true

emu-c64:	$(PROG_c64)
	$(EMU) -autostartprgmode 1 $<

# A build on a disk image of its own, for the tests (the file picker
# lists it) and the REU builds: a demo with overlays, such as osciiui, has
# them in build/<demo>-c64reu.non, which the program loads from its disk,
# so both go on it.  The MEGA65's is a D81 (the editor's attic RAM build
# has its overlays in a file of another name, OVNAME_<build>).
OVNAME_edit-mega65xmem := edit-m65x.non
build/%.d64:	build/%.prg
	c1541 -format $*,01 d64 $@ -write $< $*.prg \
	    $$(test -f build/$*.non && echo -write build/$*.non $*.non) > /dev/null

build/%.d81:	build/%.prg
	c1541 -format $*,01 d81 $@ -write $< $*.prg \
	    $(if $(OVNAME_$*),-write build/$(OVNAME_$*) $(OVNAME_$*)) > /dev/null

emu-c64reu:	build/$(DEMO)-c64reu.d64
	$(EMU_CMD) $(EMU_BASE) $(EMU_REU) -autostart $<

# Tests: a script of keys and of what the screen must show, typed into a
# demo by tools/uictl.py from outside (the keyboard buffer and SHFLAG), in
# VICE through its monitor or on a C64 Ultimate.  See the README, "Testing
# with uictl".
TEST_DEMOS := $(basename $(notdir $(wildcard test/*.uictl)))

test:	$(foreach d,$(TEST_DEMOS),build/$(d)-c64.d64 build/$(d)-c64reu.d64)
	@for d in $(TEST_DEMOS); do \
	    tools/uitest.sh build/$$d-c64.d64 test/$$d.uictl > /dev/null && echo "ok: $$d-c64" || { echo "FAILED: $$d-c64"; exit 1; }; \
	    tools/uitest.sh build/$$d-c64reu.d64 test/$$d.uictl -reu -reusize $(EMU_REUSIZE) > /dev/null \
	        && echo "ok: $$d-c64reu" || { echo "FAILED: $$d-c64reu"; exit 1; }; \
	done

# every script against the Plus/4's builds, in xplus4 (the ROMs switched
# out: the library's plus4ram)
PLUS4_TEST = X64=xplus4 MODEL=plus4ntsc KIND=plus4 tools/uitest.sh
test-plus4:	$(foreach d,$(TEST_DEMOS),build/$(d)-plus4.d64)
	@for d in $(TEST_DEMOS); do \
	    $(PLUS4_TEST) build/$$d-plus4.d64 test/$$d.uictl > /dev/null \
	        && echo "ok: $$d-plus4" || { echo "FAILED: $$d-plus4"; exit 1; }; \
	done

test-c64:	build/$(DEMO)-c64.d64
	tools/uitest.sh $< test/$(DEMO).uictl

test-c64reu:	build/$(DEMO)-c64reu.d64
	tools/uitest.sh $< test/$(DEMO).uictl -reu -reusize $(EMU_REUSIZE)

# (the program is loaded by Xemu; its disk is in drive 8 for the file picker)
test-mega65:	$(PROG_mega65) build/$(DEMO)-mega65.d81
	tools/m65test.sh $< test/$(DEMO).uictl -8 build/$(DEMO)-mega65.d81

test-mega65xmem:	build/$(DEMO)-mega65xmem.prg build/$(DEMO)-mega65xmem.d81
	tools/m65test.sh $< test/$(DEMO).uictl -8 build/$(DEMO)-mega65xmem.d81

# every script against the MEGA65's builds, plain and extended memory
M65_TESTS := $(foreach d,$(TEST_DEMOS),$(d)-mega65 $(if $(filter $(d),$(XMEM_SKIP_mega65)),,$(d)-mega65xmem))
test-m65:	$(foreach b,$(M65_TESTS),build/$(b).prg build/$(b).d81)
	@for b in $(M65_TESTS); do \
	    tools/m65test.sh build/$$b.prg test/$${b%-mega65*}.uictl -8 build/$$b.d81 > /dev/null \
	        && echo "ok: $$b" || { echo "FAILED: $$b"; exit 1; }; \
	done

# every script against the Picocomputer's builds, in its emulator, which
# uictl starts itself in a directory of its own with the program
test-rp6502:	$(foreach d,$(TEST_DEMOS),build/$(d)-rp6502.rp6502)
	@for d in $(TEST_DEMOS); do \
	    python3 tools/uictl.py rp6502 --rom build/$$d-rp6502.rp6502 test/$$d.uictl > /dev/null \
	        && echo "ok: $$d-rp6502" || { echo "FAILED: $$d-rp6502"; exit 1; }; \
	done

# the scripts in MAME's F256K (a MAME that has the machine, its ROM set and
# an SD card image with a FAT32 partition: the emulator's directory, the
# one emu-f256 runs; F256_DIR or each of them).  The ROM set is the one
# with the newer MicroKernel where there is one (F256_NEW_ROMS): with the
# January 2025 kernel's, MAME can hang in the kernel's interrupt handler
# when the machine starts again after a program, so SuperBASIC does not
# come back (the editor's script ends with that).
F256_DIR ?= ../f256
F256_MAME ?= $(F256_DIR)/f256
F256_NEW_ROMS ?= $(HOME)/Emulation/F256/roms-kernel-2026-12
F256_ROMS ?= $(if $(wildcard $(F256_NEW_ROMS)/f256k.zip),$(F256_NEW_ROMS),$(F256_DIR)/roms)
F256_SDCARD ?= $(F256_DIR)/sdcard.img
F256_TEST = python3 tools/uictl.py f256 --mame $(F256_MAME) --roms $(F256_ROMS) --sdcard $(F256_SDCARD)
test-f256:	$(foreach d,$(TEST_DEMOS),build/$(d)-f256.pgz)
	@for d in $(TEST_DEMOS); do \
	    $(F256_TEST) --rom build/$$d-f256.pgz test/$$d.uictl > /dev/null \
	        && echo "ok: $$d-f256" || { echo "FAILED: $$d-f256"; exit 1; }; \
	done

# one, showing the screens it prints
test-f256-one:	build/$(DEMO)-f256.pgz
	$(F256_TEST) --rom $< test/$(DEMO).uictl

test-c64u:	build/$(DEMO)-c64.prg
	c64u runners run-prg-upload $<
	python3 tools/uictl.py c64u test/$(DEMO).uictl

emu-c128reu:	build/$(DEMO)-c128reu.prg
	x128 $(VICE_KEYMAP) -reu -reusize $(EMU_REUSIZE) -autostartprgmode 1 $<

emu-cx16:	$(PROG_cx16)
	x16emu -scale 2 -fsroot build -run -prg $<

emu-pet32:	$(PROG_pet32)
	xpet $(VICE_KEYMAP) -model 4032 -autostartprgmode 1 $<

emu-c128:	$(PROG_c128)
	x128 $(VICE_KEYMAP) -autostartprgmode 1 $<

emu-vic20:	$(PROG_vic20)
	xvic $(VICE_KEYMAP) -model vic20ntsc -memory 24k -autostartprgmode 1 $<

emu-plus4:	$(PROG_plus4)
	xplus4 -default $(VICE_KEYMAP) -model plus4ntsc -autostartprgmode 1 $<

emu-mega65:	$(PROG_mega65)
	xmega65 -model 5 -besure -videostd 1 -prgmode 65 -prg $<

# the attic RAM build, with its disk in drive 8 (the editor's overlays are
# on it): make emu-mega65xmem DEMO=edit
emu-mega65xmem:	build/$(DEMO)-mega65xmem.prg build/$(DEMO)-mega65xmem.d81
	xmega65 -model 5 -besure -videostd 1 -prgmode 65 -8 build/$(DEMO)-mega65xmem.d81 -prg $<

emu-f256:	$(PROG_f256)
	env MTOOLSRC=../f256/mtools.rc mcopy -n -o $< p:$(DEMO).pgz
	(cd ../f256 && ./f256 f256k -rompath $(abspath $(F256_ROMS)) -sound none -window -resolution 1440x900 -harddisk ./sdcard.img)

emu-rp6502:	$(PROG_rp6502)
	rp6502-emu $<

push-to-c64u:	$(PROG_c64)
	c64u runners run-prg-upload $<

# the files each build was built from (DEPARGS); a build without its .d
# (from before, or a failed one) is made again
-include build/*.d
$(foreach p,$(PROGS),$(if $(wildcard $(basename $(p)).d),,$(eval $(p): FORCE)))
.PHONY: FORCE
FORCE:

#
# end-of-file
#
