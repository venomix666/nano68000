
# CP/M-68K BIOS build using cpm68emu and the original DR tools

CPM68EMU  ?= ./tools/cpm68emu
CPMTOOLS  ?= cpmcp
EMUBIOS	  ?= tools/emubios.srec

RAMDISK   ?= disks/cpm68k13.ramdisk.bin
BIOS_SRC  ?= bios/bios.s
ANSI_SRC  ?= bios/ansi.s

BUILD     := build
BUILD_DISK := $(BUILD)/ramdisk.bin
COMMANDS  := $(BUILD)/build.cmd


BIOS_NAME := BIOS.S
ANSI_NAME := ANSI.S
SYSTEM_REL := CPM.REL
SYSTEM_SYS := CPMBUILD.SYS
SREC_OUTPUT ?= $(BUILD)/CPM.S68

# Set this to the address where the CP/M system should reside.
# This is a hexadecimal address without the 0x prefix.
#
# FF0000 is the address used by cpm68emu, NOT necessarily your board.
SYSTEM_BASE ?= 7F0000
SYSTEM_ENTRY ?= $(SYSTEM_BASE)
# CP/M disk format
DISK_FORMAT ?= em68k

# Final output
OUTPUT ?= $(BUILD)/CPM.SYS

.PHONY: all clean prepare check

all: check $(OUTPUT)

check:
	@test -n "$(SYSTEM_BASE)" || \
	    (echo "ERROR: specify SYSTEM_BASE, e.g. make SYSTEM_BASE=FF0000"; exit 1)
	@test -x "$(CPM68EMU)" || \
	    (echo "ERROR: cpm68emu not found or not executable: $(CPM68EMU)"; exit 1)
	@test -f "$(RAMDISK)" || \
	    (echo "ERROR: RAM disk image not found: $(RAMDISK)"; exit 1)
	@test -f "$(BIOS_SRC)" || \
	    (echo "ERROR: BIOS source not found: $(BIOS_SRC)"; exit 1)

prepare: check
	mkdir -p $(BUILD)
	cp $(RAMDISK) $(BUILD_DISK)
	cp $(EMUBIOS) $(BUILD)/emubios.srec
	$(CPMTOOLS) -f $(DISK_FORMAT) \
	    $(BUILD_DISK) $(BIOS_SRC) 0:$(BIOS_NAME)
	$(CPMTOOLS) -f $(DISK_FORMAT) \
	    $(BUILD_DISK) $(ANSI_SRC) 0:$(ANSI_NAME)


$(COMMANDS): prepare
	@printf '%s\n' \
	    'AS68.REL -I AS68INIT' \
	    'AS68.REL $(BIOS_NAME)' \
		'AS68.REL $(ANSI_NAME)' \
	    'LO68.REL -R -UCPM -O $(SYSTEM_REL) CPMLIB BIOS.O ANSI.O' \
	    'SIZE68.REL $(SYSTEM_REL)' \
	    'RELOC.REL -B$(SYSTEM_BASE) $(SYSTEM_REL) $(SYSTEM_SYS)' \
	    'SENDC68.REL $(SYSTEM_SYS) >CPM.S68' \
		'WRITE CPM.S68' \
		'WRITE $(SYSTEM_SYS)' \
	    'QUIT' > $(COMMANDS)

$(OUTPUT): $(COMMANDS)
	rm -f $(BUILD)/$(SYSTEM_SYS)
	cd $(BUILD) && \
	    ../$(CPM68EMU) -I build.cmd ramdisk.bin
	@test -s $(BUILD)/$(SYSTEM_SYS) || \
	    (echo "ERROR: CPM.SYS was not generated"; exit 1)
	@cp $(BUILD)/$(SYSTEM_SYS) $(OUTPUT)
	@echo
	@echo "CP/M-68K system generated: $(OUTPUT)"
	@wc -c $(OUTPUT)

clean:
	rm -rf $(BUILD)

