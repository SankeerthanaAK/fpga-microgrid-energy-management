#include <Arduino.h>
#include <Wire.h>
#include <Adafruit_INA219.h>
#include <math.h>

HardwareSerial FPGAUART(2);
Adafruit_INA219 ina219;

// ======================================================================
// FPGA STATUS RECEIVER   (UART2 RX = GPIO16  <-  FPGA return line)
//   * a compact status block every 2 seconds
//   * a highlighted "*** FPGA STATE CHANGE ***" line the moment the
//     FPGA's state changes (emergency, load shedding, fault, node online)
// Serial Monitor commands (type the letter, press Enter):
//   q = hide / show this node's own output      h = help
//   plus this node's DEMO commands (see nodeCommand() further down)
// Frame (18 bytes): A5 | id | V(2) | I(2) | P(2) | Batt(2) | fault | flags |
//                   health | pktS | pktB | pktL | XOR(bytes 1..15) | 5A
// ======================================================================
bool showNodeOutput = true;
void nodeCommand(char c);   // defined in each sketch: demo commands
void nodeHelp();

// Node's own messages go through LOG so that 'q' can silence them.
struct NodeLog {
  template <typename... A> void print(A... a)   { if (showNodeOutput) Serial.print(a...); }
  template <typename... A> void println(A... a) { if (showNodeOutput) Serial.println(a...); }
};
NodeLog LOG;

struct FpgaNodeData { bool valid; uint16_t v; int16_t i; int16_t p; };
FpgaNodeData fpgaNode[4];                  // index 1 = solar, 2 = battery, 3 = load
uint8_t  fpgaPkts[4];
uint16_t fpgaBattWh = 0;
uint8_t  fpgaFault = 0, fpgaFlags = 0, fpgaHealth = 0;
bool     fpgaHave = false;
uint8_t  fpgaPrevFlags = 0xFF, fpgaPrevFault = 0xFF, fpgaPrevOnline = 0xFF;
uint8_t  fpgaBuf[18];
int      fpgaIdx = 0;
unsigned long fpgaBytes = 0, fpgaOk = 0, fpgaBad = 0, fpgaLastByte = 0, fpgaLastSummary = 0;

const char* fpgaNodeName(int id)
{
  if (id == 1) return "SOLAR  ";
  if (id == 2) return "BATTERY";
  if (id == 3) return "LOAD   ";
  return "?      ";
}

const char* fpgaFaultName(uint8_t f)
{
  switch (f) {
    case 0: return "none";
    case 1: return "SHORT CIRCUIT";
    case 2: return "OVER-CURRENT";
    case 3: return "OVER-VOLTAGE";
    case 4: return "NODE FAILURE";
    case 5: return "COMMUNICATION";
    case 6: return "LOW BATTERY";
    case 7: return "ENERGY DEFICIT";
    default: return "?";
  }
}

const char* fpgaStateText(uint8_t fl)
{
  if (fl & 0x01)            return "E-STOP - all loads OFF (press BTN1)";
  if (fl & 0x08)            return "HARD TRIP - all loads OFF";
  if (fl & 0x10)            return "EMERGENCY - critical load only";
  if (!(fl & 0x02))         return "STARTING - waiting for all nodes";
  if ((fl & 0xE0) != 0xE0)  return "LOAD SHEDDING";
  return "NORMAL";
}

void fpgaPrintRelays(uint8_t fl)
{
  Serial.printf("CRIT=%s MED=%s LOW=%s",
                (fl & 0x20) ? "ON " : "off", (fl & 0x40) ? "ON " : "off", (fl & 0x80) ? "ON " : "off");
}

void fpgaFrameReceived()
{
  uint8_t x = 0;
  for (int k = 1; k <= 15; k++) x ^= fpgaBuf[k];
  if (fpgaBuf[17] != 0x5A || fpgaBuf[16] != x) { fpgaBad++; return; }
  fpgaOk++;

  int id = fpgaBuf[1];
  if (id >= 1 && id <= 3) {
    fpgaNode[id].valid = true;
    fpgaNode[id].v = (fpgaBuf[2] << 8) | fpgaBuf[3];
    fpgaNode[id].i = (int16_t)((fpgaBuf[4] << 8) | fpgaBuf[5]);
    fpgaNode[id].p = (int16_t)((fpgaBuf[6] << 8) | fpgaBuf[7]);
  }
  fpgaBattWh = (fpgaBuf[8] << 8) | fpgaBuf[9];
  fpgaFault  = fpgaBuf[10] & 0x0F;
  fpgaFlags  = fpgaBuf[11];
  fpgaHealth = fpgaBuf[12];
  fpgaPkts[1] = fpgaBuf[13]; fpgaPkts[2] = fpgaBuf[14]; fpgaPkts[3] = fpgaBuf[15];
  fpgaHave = true;

  uint8_t online = fpgaHealth & 0x07;
  if (fpgaFlags != fpgaPrevFlags || fpgaFault != fpgaPrevFault || online != fpgaPrevOnline) {
    if (fpgaPrevFlags != 0xFF) {            // not the very first frame
      Serial.printf("\n*** FPGA STATE CHANGE at %lus: %s | ", millis() / 1000, fpgaStateText(fpgaFlags));
      fpgaPrintRelays(fpgaFlags);
      Serial.printf(" | Fault: %s | Online S/B/L=%d%d%d ***\n\n", fpgaFaultName(fpgaFault),
                    online & 1, (online >> 1) & 1, (online >> 2) & 1);
    }
    fpgaPrevFlags = fpgaFlags; fpgaPrevFault = fpgaFault; fpgaPrevOnline = online;
  }
}

void fpgaPrintSummary()
{
  if (!fpgaHave) {
    Serial.printf("[FPGA] no status received yet (bytes=%lu) - check FPGA -> GPIO16 wire\n", fpgaBytes);
    return;
  }
  Serial.printf("\n=============== FPGA STATUS  (t=%lus) ===============\n", millis() / 1000);
  Serial.printf(" System : %s\n", fpgaStateText(fpgaFlags));
  Serial.print (" Relays : "); fpgaPrintRelays(fpgaFlags);
  Serial.printf("    Fault: %s\n", fpgaFaultName(fpgaFault));
  for (int id = 1; id <= 3; id++) {
    bool online  = (fpgaHealth >> (id - 1)) & 1;
    bool healthy = (fpgaHealth >> (id + 3)) & 1;
    Serial.printf(" %s: ", fpgaNodeName(id));
    if (fpgaNode[id].valid)
      Serial.printf("%5.2f V %7.3f A %6.2f W", fpgaNode[id].v / 100.0, fpgaNode[id].i / 1000.0, fpgaNode[id].p / 100.0);
    else
      Serial.print ("       no data yet       ");
    Serial.printf(" | %s | %s | pkts %3u\n", online ? "online " : "OFFLINE", healthy ? "healthy" : "FAULT  ", fpgaPkts[id]);
  }
  Serial.printf(" Battery stored: %.2f Wh        frames ok=%lu bad=%lu\n", fpgaBattWh / 100.0, fpgaOk, fpgaBad);
  Serial.println("======================================================");
}

void fpgaHandleCommands()
{
  while (Serial.available()) {
    char c = Serial.read();
    if (c == 'q' || c == 'Q') {
      showNodeOutput = !showNodeOutput;
      Serial.printf("[this node's own output %s]\n", showNodeOutput ? "ON" : "OFF - type q to show it again");
    } else if (c == 'h' || c == 'H') {
      Serial.println("Commands: q = hide/show this node's own output, h = help");
      nodeHelp();
    } else if (c != '\n' && c != '\r' && c != ' ') {
      nodeCommand(c);
    }
  }
}

// Call once per loop()
void fpgaService()
{
  fpgaHandleCommands();
  while (FPGAUART.available()) {
    uint8_t b = FPGAUART.read();
    fpgaBytes++;
    unsigned long now = millis();
    // A frame takes 1.6 ms but may be read across two loop() passes; frames
    // are ~330 ms apart. A gap > 100 ms starts a new frame (resync after reset).
    if (now - fpgaLastByte > 100) fpgaIdx = 0;
    fpgaLastByte = now;
    if (fpgaIdx == 0 && b != 0xA5) continue;
    fpgaBuf[fpgaIdx++] = b;
    if (fpgaIdx == 18) { fpgaFrameReceived(); fpgaIdx = 0; }
  }
  if (millis() - fpgaLastSummary >= 2000) {
    fpgaLastSummary = millis();
    fpgaPrintSummary();
  }
}
// ======================================================================


// Local relay control removed: the FPGA is the central controller and
// drives the relays (GPIO5 was wired to relay IN1 and fought the FPGA pin).

const float MAX_VOLTAGE = 15.0;
const float MAX_CURRENT = 2.0;

bool ina219Available = false;

float energy_Wh = 0.0;
float voltage = 5.0;
float current_A = 0.20;
float power_W = 1.0;

unsigned long previousMillis = 0;
unsigned long lastUpdate = 0;

uint16_t crc16Update(uint16_t crc, uint8_t data)
{
  crc ^= (uint16_t)data << 8;

  for (int i = 0; i < 8; i++)
  {
    if (crc & 0x8000)
      crc = (crc << 1) ^ 0x1021;
    else
      crc <<= 1;
  }
  return crc;
}

void put16(uint8_t *p, int i, uint16_t v)
{
  p[i] = (v >> 8) & 0xFF;
  p[i + 1] = v & 0xFF;
}

uint16_t encodeUnsigned(float v, float scale)
{
  if (!isfinite(v) || v <= 0) return 0;

  float x = roundf(v * scale);
  if (x > 65535) x = 65535;

  return (uint16_t)x;
}

int16_t encodeSigned(float v, float scale)
{
  if (!isfinite(v)) return 0;

  float x = roundf(v * scale);
  if (x > 32767) x = 32767;
  if (x < -32768) x = -32768;

  return (int16_t)x;
}

// ======================================================================
// DEMO COMMANDS (Serial Monitor):
//   v = over-voltage (16 V)   c = over-current (2.5 A)
//   s = short circuit (3.5 A) n = normal readings
// Over-voltage / over-current trip after 2 packets in a row (~2 s);
// a short circuit trips on the first packet. All give a HARD TRIP (all off).
// ======================================================================
char demoMode = 0;

void nodeHelp()
{
  Serial.println("Load demo: v = over-voltage 16 V, c = over-current 2.5 A, s = short circuit 3.5 A, n = normal");
}

void nodeCommand(char c)
{
  c = tolower(c);
  if (c == 'v' || c == 'c' || c == 's') demoMode = c;
  else if (c == 'n') demoMode = 0;
  else return;
  Serial.printf("[DEMO] load readings: %s\n",
                demoMode == 'v' ? "OVER-VOLTAGE 16.00 V" :
                demoMode == 'c' ? "OVER-CURRENT 2.500 A" :
                demoMode == 's' ? "SHORT CIRCUIT 3.500 A" : "normal");
}

void sendPacket()
{
  uint8_t packet[13];

  packet[0] = 0xAA;
  packet[1] = 0x03;

  put16(packet, 2, encodeUnsigned(voltage, 100));
  put16(packet, 4, (uint16_t)encodeSigned(current_A, 1000));
  put16(packet, 6, (uint16_t)encodeSigned(power_W, 100));
  put16(packet, 8, encodeUnsigned(energy_Wh, 100));

  packet[10] = 0x01;

  uint16_t crc = 0xFFFF;

  for (int i = 1; i <= 10; i++)
    crc = crc16Update(crc, packet[i]);

  packet[11] = (crc >> 8) & 0xFF;
  packet[12] = crc & 0xFF;

  size_t sent = FPGAUART.write(packet, sizeof(packet));
  FPGAUART.flush();

  LOG.print("UART TX: ");

  for (int i = 0; i < 13; i++)
  {
    if (packet[i] < 0x10) LOG.print("0");
    LOG.print(packet[i], HEX);
    LOG.print(" ");
  }

  LOG.println();

  LOG.println(sent == 13 ?
    "UART TRANSMISSION SUCCESS" :
    "UART TRANSMISSION ERROR");
}

void setup()
{
  Serial.begin(115200);

  // UART2: RX GPIO16, TX GPIO17
  FPGAUART.setRxBufferSize(1024);     // FPGA status frames
  FPGAUART.begin(115200, SERIAL_8N1, 16, 17);

  Wire.begin(21, 22);


  ina219Available = ina219.begin();

  if (ina219Available)
    Serial.println("INA219 DETECTED - REAL SENSOR MODE");
  else
    Serial.println("INA219 NOT DETECTED - SIMULATION MODE");

  previousMillis = millis();
  lastUpdate = millis();

  Serial.println("LOAD NODE ONLINE");
  Serial.println("NODE ID: 0x03");

  Serial.println("Type h + Enter in the Serial Monitor for commands (q hides this node's output).");
}

void loop()
{
  unsigned long now = millis();

  if (ina219Available)
  {
    voltage = ina219.getBusVoltage_V();
    current_A = ina219.getCurrent_mA() / 1000.0;
    power_W = voltage * current_A;
  }
  else
  {
    // Simulation values for communication testing only
    voltage = 5.0;
    current_A = 0.20;
    power_W = voltage * current_A;
  }

  // DEMO overrides (Serial Monitor: v / c / s / n)
  if (demoMode == 'v') voltage = 16.0;      // over-voltage  (> 15 V)
  if (demoMode == 'c') current_A = 2.5;     // over-current  (> 2 A)
  if (demoMode == 's') current_A = 3.5;     // short circuit (>= 3 A)
  if (demoMode) power_W = voltage * current_A;

  float elapsedHours =
    (now - previousMillis) / 3600000.0;

  energy_Wh += power_W * elapsedHours;
  previousMillis = now;

  if (now - lastUpdate >= 1000)
  {
    lastUpdate = now;

    bool fault =            // local check, for this printout only
      voltage > MAX_VOLTAGE ||
      current_A > MAX_CURRENT;


    LOG.println("----------------------------");

    LOG.print("Voltage: ");
    LOG.print(voltage, 2);
    LOG.println(" V");

    LOG.print("Current: ");
    LOG.print(current_A, 3);
    LOG.println(" A");

    LOG.print("Power: ");
    LOG.print(power_W, 2);
    LOG.println(" W");

    LOG.print("Energy: ");
    LOG.print(energy_Wh, 4);
    LOG.println(" Wh");

    LOG.print("MODE: ");
    LOG.println(ina219Available ? "REAL SENSOR" : "SIMULATION");

    LOG.print("STATUS: ");
    LOG.println(fault ? "FAULT" : "NORMAL");

    sendPacket();
  }

  fpgaService();                       // FPGA status receiver
}
