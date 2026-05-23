MCU      = attiny2313
PART     = t2313
F_CPU    = 10000000UL

PROGRAMMER = avrispmkII
PORT       = usb

TARGET = coffeeTimer

AVR_CC      = avr-gcc
AVR_OBJCOPY = avr-objcopy
AVR_SIZE    = avr-size
AVRDUDE     = avrdude

CFLAGS = \
	-mmcu=$(MCU) \
	-DF_CPU=$(F_CPU) \
	-Os \
	-flto \
	-std=gnu11 \
	-Wall \
	-Wextra \
	-ffunction-sections \
	-fdata-sections \
	-fno-inline-small-functions \
	-fno-split-wide-types

LDFLAGS = \
	-mmcu=$(MCU) \
	-flto \
	-Wl,--gc-sections \
	-Wl,--relax

AVR_SRCS = \
	avr2313.c \
	copilot_cords.c

AVR_OBJS = $(AVR_SRCS:.c=.o)

.PHONY: all copilot flash upload clean size fuse-read analyze clean-analyze

ANALYZE_CFLAGS = \
	-mmcu=$(MCU) \
	-DF_CPU=$(F_CPU) \
	-Os \
	-std=gnu11 \
	-Wall \
	-Wextra \
	-ffunction-sections \
	-fdata-sections

AVR_NM = avr-nm

all: $(TARGET).hex

analyze: clean-analyze
	$(AVR_CC) $(ANALYZE_CFLAGS) -c avr2313.c -o avr2313.analyze.o
	$(AVR_CC) $(ANALYZE_CFLAGS) -c copilot_cords.c -o copilot_cords.analyze.o
	$(AVR_SIZE) avr2313.analyze.o copilot_cords.analyze.o
	$(AVR_NM) --size-sort -S avr2313.analyze.o
	$(AVR_NM) --size-sort -S copilot_cords.analyze.o

clean-analyze:
	rm -f *.analyze.o

copilot:
	stack build
	stack run

copilot_cords.c copilot_cords.h: copilot

%.o: %.c copilot_cords.h
	$(AVR_CC) $(CFLAGS) -c $< -o $@

$(TARGET).elf: copilot_cords.c copilot_cords.h $(AVR_OBJS)
	$(AVR_CC) $(LDFLAGS) $(AVR_OBJS) -o $@

$(TARGET).hex: $(TARGET).elf
	$(AVR_OBJCOPY) -O ihex -R .eeprom $< $@
	$(AVR_SIZE) --mcu=$(MCU) --format=avr $<

flash: $(TARGET).hex
	$(AVRDUDE) -c $(PROGRAMMER) -P $(PORT) -p $(PART) -U flash:w:$(TARGET).hex:i

upload: flash

size: $(TARGET).elf
	$(AVR_SIZE) --mcu=$(MCU) --format=avr $<

fuse-read:
	$(AVRDUDE) -c $(PROGRAMMER) -P $(PORT) -p $(PART) \
		-U lfuse:r:-:h \
		-U hfuse:r:-:h \
		-U efuse:r:-:h

clean:
	rm -f *.o *.elf *.hex