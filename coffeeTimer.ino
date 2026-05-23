# include <Arduino.h>

extern "C" {
  # include "copilot_cords.h"
}

void setup() {
  pinMode(12, INPUT_PULLUP);
  pinMode(13, OUTPUT);
}

bool sensorValue = false;

void readSensor() {
  sensorValue = (LOW == digitalRead(12));
}

void goto_sleep() {
  // Goto sleep mode on avr.
}

void change_led(bool x){
    if (x) {
        digitalWrite(13, HIGH);
    } else {
        digitalWrite(13, LOW);
    }
}

void loop() {
  readSensor();
  delay(1);
  step();
}