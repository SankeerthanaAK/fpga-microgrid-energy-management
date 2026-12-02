#include <Arduino.h>
#include <math.h>

// Dedicated UART2 for FPGA
HardwareSerial FPGAUART(2);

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


// UART2 pins
#define FPGA_RX 16
#define FPGA_TX 17

float voltage = 0.0;
float current_A = 0.0;
float power_W = 0.0;
float energy_Wh = 0.0;

unsigned long previousMillis = 0;
unsigned long lastPacket = 0;

float sunlight = 0.75;
bool cloudy = false;
unsigned long cloudChangeTime = 0;

uint16_t crc16_update(uint16_t crc, uint8_t data)
{
    crc ^= ((uint16_t)data << 8);

    for (int i = 0; i < 8; i++)
    {
        if (crc & 0x8000)
            crc = (crc << 1) ^ 0x1021;
        else
            crc <<= 1;
    }

    return crc;
}

uint16_t calculateCRC(
    uint8_t nodeID,
    uint16_t voltage,
    uint16_t current,
    uint16_t power,
    uint16_t energy,
    uint8_t status)
{
    uint16_t crc = 0xFFFF;

    crc = crc16_update(crc, nodeID);

    crc = crc16_update(crc, highByte(voltage));
    crc = crc16_update(crc, lowByte(voltage));

    crc = crc16_update(crc, highByte(current));
    crc = crc16_update(crc, lowByte(current));

    crc = crc16_update(crc, highByte(power));
    crc = crc16_update(crc, lowByte(power));

    crc = crc16_update(crc, highByte(energy));
    crc = crc16_update(crc, lowByte(energy));

    crc = crc16_update(crc, status);

    return crc;
}

// ======================================================================
// DEMO COMMANDS (Serial Monitor):  d = toggle darkness (solar ~0 W)
// With little solar the FPGA sees a power deficit and sheds the LOW load
// (and the MEDIUM load too when the deficit is 1 W or more).
// ======================================================================
bool demoDark = false;

void nodeHelp()
{
  Serial.println("Solar demo: d = toggle darkness (solar ~0 W -> FPGA load shedding)");
}

void nodeCommand(char c)
{
  if (c == 'd' || c == 'D') {
    demoDark = !demoDark;
    Serial.printf("[DEMO] darkness %s\n", demoDark ? "ON  (solar ~0 W)" : "OFF (normal sunlight simulation)");
  }
}

void sendPacket()
{
    uint16_t voltage_i = (uint16_t)(voltage * 100);
    uint16_t current_i = (uint16_t)(current_A * 1000);
    uint16_t power_i = (uint16_t)(power_W * 100);
    uint16_t energy_i = (uint16_t)(energy_Wh * 100);

    uint8_t status = 0x01;

    uint16_t crc = calculateCRC(
        0x01,
        voltage_i,
        current_i,
        power_i,
        energy_i,
        status
    );

    uint8_t packet[13];

    packet[0] = 0xAA;
    packet[1] = 0x01;

    packet[2] = highByte(voltage_i);
    packet[3] = lowByte(voltage_i);

    packet[4] = highByte(current_i);
    packet[5] = lowByte(current_i);

    packet[6] = highByte(power_i);
    packet[7] = lowByte(power_i);

    packet[8] = highByte(energy_i);
    packet[9] = lowByte(energy_i);

    packet[10] = status;

    packet[11] = highByte(crc);
    packet[12] = lowByte(crc);

    size_t sent = FPGAUART.write(packet, sizeof(packet));
    FPGAUART.flush();

    LOG.print("UART TX: ");

    for (int i = 0; i < 13; i++)
    {
        if (packet[i] < 0x10)
            LOG.print("0");

        LOG.print(packet[i], HEX);
        LOG.print(" ");
    }

    LOG.println();

    if (sent == sizeof(packet))
        LOG.println("FPGA UART: TRANSMISSION SUCCESS");
    else
        LOG.println("FPGA UART: TRANSMISSION ERROR");
}

void setup()
{
    Serial.begin(115200);

    FPGAUART.setRxBufferSize(1024);     // FPGA status frames
    FPGAUART.begin(115200, SERIAL_8N1, FPGA_RX, FPGA_TX);

    randomSeed(analogRead(34));

    previousMillis = millis();
    lastPacket = millis();

    cloudChangeTime = millis() + 8000;

    Serial.println("================================");
    Serial.println("          SOLAR NODE");
    Serial.println("     DYNAMIC SIMULATION");
    Serial.println("================================");
    Serial.println("USB SERIAL: ONLINE");
    Serial.println("FPGA UART2: INITIALIZED");

  Serial.println("Type h + Enter in the Serial Monitor for commands (q hides this node's output).");
}

void loop()
{
    unsigned long now = millis();

    if (now >= cloudChangeTime)
    {
        cloudy = !cloudy;
        cloudChangeTime = now + random(6000, 12000);
    }

    sunlight += random(-8, 9) / 100.0;

    if (sunlight > 1.0) sunlight = 1.0;
    if (sunlight < 0.25) sunlight = 0.25;

    float effectiveSunlight = sunlight;

    if (cloudy)
        effectiveSunlight *= 0.45;

    voltage = 4.2 + effectiveSunlight;
    current_A = 0.05 + (0.75 * effectiveSunlight);

    voltage += random(-5, 6) / 100.0;
    current_A += random(-10, 11) / 1000.0;

    if (voltage < 0) voltage = 0;
    if (current_A < 0) current_A = 0;

    // DEMO: 'd' = darkness (almost no solar current) to show load shedding
    if (demoDark) current_A = 0.01;

    power_W = voltage * current_A;

    float elapsedHours =
        (now - previousMillis) / 3600000.0;

    energy_Wh += power_W * elapsedHours;
    previousMillis = now;

    if (now - lastPacket >= 1000)
    {
        lastPacket = now;

        LOG.println("--------------------------------");
        LOG.print("Weather  : ");
        LOG.println(cloudy ? "CLOUDY" : "CLEAR");

        LOG.print("Voltage  : ");
        LOG.print(voltage, 2);
        LOG.println(" V");

        LOG.print("Current  : ");
        LOG.print(current_A, 3);
        LOG.println(" A");

        LOG.print("Power    : ");
        LOG.print(power_W, 3);
        LOG.println(" W");

        LOG.print("Energy   : ");
        LOG.print(energy_Wh, 5);
        LOG.println(" Wh");

        sendPacket();
    }

    delay(20);

  fpgaService();                       // FPGA status receiver
}

