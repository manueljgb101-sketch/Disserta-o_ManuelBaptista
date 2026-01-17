// ==========================
// BIBLIOTECAS
// ==========================
#include <WiFi.h>
#include <WebServer.h>
#include <WebSocketsServer.h>

// ==========================
// CONFIGURAÇÕES BÁSICAS
// ==========================
const char* ssid = "iPhone de Manuel";
const char* password = "ohnhenhe";

const int rows = 4;
const int cols = 5;
int rowPins[rows] = {18, 19, 21, 22};
int colPins[cols] = {23, 25, 26, 27, 32};

const int tempPin = 34;
const float maxTemp = 41.0; // °C limite de segurança

// ==========================
// SERVIDORES
// ==========================
WebServer server(80);
WebSocketsServer webSocket = WebSocketsServer(81);

// ==========================
// VARIÁVEIS GLOBAIS
// ==========================
#define BUFFER_SIZE 256
char inputBuffer[BUFFER_SIZE];

bool running = false;
int faseCount = 0;
int currentFase = 0;
unsigned long faseStart = 0;
unsigned long lastTempUpdate = 0;

bool leds[10][rows][cols];
unsigned long temposPorFase[10]; // em ms

// ==========================
// FUNÇÕES AUXILIARES
// ==========================
float readTemperature() {
  int reading = analogRead(tempPin);
  float voltage = reading * (3.3 / 4095.0);
  return (voltage - 0.5) * 100.0;
}

void clearAllLEDs() {
  for (int r = 0; r < rows; r++) digitalWrite(rowPins[r], LOW);
  for (int c = 0; c < cols; c++) digitalWrite(colPins[c], HIGH);
}

void refreshMatrix() {
  for (int r = 0; r < rows; r++) {
    for (int rr = 0; rr < rows; rr++) digitalWrite(rowPins[rr], LOW);
    for (int c = 0; c < cols; c++) {
      digitalWrite(colPins[c], leds[currentFase][r][c] ? LOW : HIGH);
    }
    digitalWrite(rowPins[r], HIGH);
    delay(2);
  }
}

// ==========================
// PARSE DO COMANDO
// ==========================
void parseCommand(const char* cmd) {
  Serial.print("Comando recebido: ");
  Serial.println(cmd);

  for (int f = 0; f < 10; f++) {
    temposPorFase[f] = 0;
    for (int r = 0; r < rows; r++)
      for (int c = 0; c < cols; c++)
        leds[f][r][c] = false;
  }

  char buffer[BUFFER_SIZE];
  strncpy(buffer, cmd, BUFFER_SIZE - 1);
  buffer[BUFFER_SIZE - 1] = '\0';

  char* partes[20];
  int nPartes = 0;
  char* token = strtok(buffer, "|");
  while (token != NULL && nPartes < 20) {
    partes[nPartes++] = token;
    token = strtok(NULL, "|");
  }

  if (nPartes < 2) {
    Serial.println(" Comando inválido!");
    return;
  }

  int nTempos = 0;
  char* tempoToken = strtok(partes[nPartes - 1], ",");
  while (tempoToken != NULL && nTempos < 10) {
    temposPorFase[nTempos++] = atol(tempoToken) * 1000UL;
    tempoToken = strtok(NULL, ",");
  }

  faseCount = nPartes - 1;

  for (int f = 0; f < faseCount; f++) {
    char* coord = strtok(partes[f], ",");
    while (coord != NULL) {
      if (strlen(coord) == 2) {
        int linha = coord[0] - '1';
        int coluna = coord[1] - '1';
        if (linha >= 0 && linha < rows && coluna >= 0 && coluna < cols) {
          leds[f][linha][coluna] = true;
          Serial.printf("Fase %d: LED [%d,%d] = ON\n", f + 1, linha + 1, coluna + 1);
        }
      }
      coord = strtok(NULL, ",");
    }
  }

  running = true;
  currentFase = 0;
  faseStart = millis();

  Serial.printf("Tratamento iniciado: %d fases\n", faseCount);
  for (int i = 0; i < faseCount; i++) {
    Serial.printf("  Fase %d -> %lu ms\n", i + 1, temposPorFase[i]);
  }

  webSocket.broadcastTXT("STARTED");
}

// ==========================
// HTTP HANDLERS
// ==========================
void handleStart() {
  String body = server.arg("plain");
  if (body.length() > 0 && body.length() < BUFFER_SIZE) {
    body.toCharArray(inputBuffer, BUFFER_SIZE);
    parseCommand(inputBuffer);
    server.send(200, "text/plain", "OK");
  } else {
    server.send(400, "text/plain", "Comando inválido");
  }
}

void handleStop() {
  running = false;
  clearAllLEDs();
  webSocket.broadcastTXT("STOPPED");
  server.send(200, "text/plain", "STOP_OK");
  Serial.println("Tratamento interrompido manualmente.");
}

// ==========================
// WEBSOCKET HANDLER
// ==========================
void webSocketEvent(uint8_t num, WStype_t type, uint8_t * payload, size_t length) {
  switch (type) {
    case WStype_CONNECTED:
      Serial.printf("📡 App ligada [%u]\n", num);
      webSocket.sendTXT(num, "CONNECTED");
      break;
    case WStype_DISCONNECTED:
      Serial.printf("❌ App desligada [%u]\n", num);
      break;
    default:
      break;
  }
}

// ==========================
// SETUP & LOOP
// ==========================
void setup() {
  Serial.begin(115200);
  pinMode(tempPin, INPUT);

  for (int r = 0; r < rows; r++) {
    pinMode(rowPins[r], OUTPUT);
    digitalWrite(rowPins[r], LOW);
  }
  for (int c = 0; c < cols; c++) {
    pinMode(colPins[c], OUTPUT);
    digitalWrite(colPins[c], HIGH);
  }

  Serial.println("Ligando ao Wi-Fi...");
  WiFi.begin(ssid, password);
  while (WiFi.status() != WL_CONNECTED) {
    delay(500);
    Serial.print(".");
  }
  Serial.println("\n✅ Wi-Fi ligado!");
  Serial.print("IP: ");
  Serial.println(WiFi.localIP());

  server.on("/start", HTTP_POST, handleStart);
  server.on("/stop", HTTP_POST, handleStop);
  server.begin();
  Serial.println("Servidor HTTP iniciado (porta 80).");

  webSocket.begin();
  webSocket.onEvent(webSocketEvent);
  Serial.println("Servidor WebSocket iniciado (porta 81).");
}

void loop() {
  server.handleClient();
  webSocket.loop();

  if (running && faseCount > 0) {
    unsigned long now = millis();

    if (now - lastTempUpdate > 1000) {
      float temp = readTemperature();
      lastTempUpdate = now;

      char tempMsg[32];
      snprintf(tempMsg, sizeof(tempMsg), "TEMP:%.1f", temp);
      webSocket.broadcastTXT(tempMsg);

      if (temp > maxTemp) {
        Serial.printf("🔥 SOBREAQUECIMENTO: %.1f°C — tratamento parado!\n", temp);
        running = false;
        clearAllLEDs();
        webSocket.broadcastTXT("OVERHEAT");
        return;
      }
    }

    if (now - faseStart < temposPorFase[currentFase]) {
      refreshMatrix();
    } else {
      clearAllLEDs();
      currentFase++;
      if (currentFase < faseCount) {
        faseStart = millis();
        Serial.printf("➡️ Mudando para fase %d\n", currentFase + 1);
        String msg = "PHASE:" + String(currentFase + 1);
        webSocket.broadcastTXT(msg);

      } else {
        running = false;
        clearAllLEDs();
        Serial.println("✅ Tratamento concluído!");
        webSocket.broadcastTXT("FINISH");
      }
    }
  }
}