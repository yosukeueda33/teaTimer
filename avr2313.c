#include <avr/io.h>
#include <avr/interrupt.h>
#include <avr/sleep.h>
#include <util/delay.h>
#include <stdbool.h>

#include "copilot_cords.h"

bool sensorValue = false;
volatile bool wake_requested = false;

ISR(INT0_vect) {
  wake_requested = true;
}

// void readSensor(void) {
//   sensorValue = ((PIND & _BV(PD2)) == 0);
// }

void readSensor(void) {
  static uint8_t cnt = 0;
  static bool stable = false;

  bool raw = ((PIND & _BV(PD2)) == 0);

  if (raw == stable) {
    cnt = 0;
  } else {
    if (++cnt >= 20) {
      stable = raw;
      cnt = 0;
    }
  }

  sensorValue = stable;
}

void change_led(bool x) {
  if (x) {
    PORTD |= _BV(PD4);
  } else {
    PORTD &= ~_BV(PD4);
  }
}

void goto_sleep(void) {
  wake_requested = false;

  /*
    INT0 low level interrupt
    ISC01 = 0, ISC00 = 0
  */
  MCUCR &= ~(_BV(ISC01) | _BV(ISC00));

  // clear INT0 interrupt flag
  EIFR |= _BV(INTF0);

  // enable INT0
  GIMSK |= _BV(INT0);

  set_sleep_mode(SLEEP_MODE_PWR_DOWN);

  cli();
  sleep_enable();

#if defined(BODS) && defined(BODSE)
  sleep_bod_disable();
#endif

  sei();

  sleep_cpu();

  // resumed here after interrupt
  sleep_disable();

  /*
    low level interruptなので、ボタンが押されっぱなしだと
    何度も割り込みが入る。起床後は一旦INT0を止める。
  */
  GIMSK &= ~_BV(INT0);
}

void setup(void) {
  // PD2 / INT0 input
  DDRD &= ~_BV(PD2);

  // internal pull-up on PD2
  PORTD |= _BV(PD2);

  // PD4 output
  DDRD |= _BV(PD4);

  // LED off
  PORTD &= ~_BV(PD4);

  // INT0 low level
  MCUCR &= ~(_BV(ISC01) | _BV(ISC00));

  // clear INT0 flag
  EIFR |= _BV(INTF0);

  sei();
}

void loop(void) {
  readSensor();

  _delay_ms(2);

  step();
}

int main(void) {
  setup();

  while (1) {
    loop();
  }
}