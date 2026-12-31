// GroupP-Trigger.exe: reicht Daten an den PS5-Controller weiter, damit seine Trigger im Spiel Widerstand geben.
// Godot kann das nicht selbst. Das Programm versteht den Inhalt nicht: Was in den Daten steht, legt scripts/core/triggers.gd
// fest und spricht mit ihm über Ein- und Ausgabe. Läuft nur, solange ein PS5-Controller angeschlossen und die Trigger im
// Spiel eingeschaltet sind. Schließt das Spiel die Leitung, macht es die Trigger wieder locker und beendet sich.
//   Eingabe, je eine Zeile:  ?           Controller suchen
//                            \ooo\ooo..  Bytes (oktal) an den Controller schicken
//                            z\ooo..     dasselbe, aber erst zum Schluss
//   Ausgabe nach ? und wenn der Controller weg ist:  U (Kabel), B (Bluetooth) oder N (keiner da)
// Bauen: tools/trigger/build.py
#include <windows.h>
#include <setupapi.h>
#include <hidsdi.h>
#include <string>

static HANDLE pad = INVALID_HANDLE_VALUE;
static DWORD report_length = 0;

static void say(const char *s) {
	DWORD n;
	WriteFile(GetStdHandle(STD_OUTPUT_HANDLE), s, (DWORD)strlen(s), &n, nullptr);
}

static void let_go() {
	if (pad != INVALID_HANDLE_VALUE) CloseHandle(pad);
	pad = INVALID_HANDLE_VALUE;
}

// Ausgabelänge des Geräts, 0 = kein PS5-Controller (DualSense, DualSense Edge)
static DWORD output_length(const wchar_t *path) {
	HANDLE h = CreateFileW(path, 0, FILE_SHARE_READ | FILE_SHARE_WRITE, nullptr, OPEN_EXISTING, 0, nullptr);
	if (h == INVALID_HANDLE_VALUE) return 0;
	DWORD length = 0;
	HIDD_ATTRIBUTES a = {};
	a.Size = sizeof(a);
	PHIDP_PREPARSED_DATA data = nullptr;
	HIDP_CAPS caps = {};
	if (HidD_GetAttributes(h, &a) && HidD_GetPreparsedData(h, &data)) {
		HidP_GetCaps(data, &caps);
		HidD_FreePreparsedData(data);
#ifdef PROBE
		char line[80];
		wsprintfA(line, "# %04x:%04x usage %x:%x out %d\n", a.VendorID, a.ProductID, caps.UsagePage, caps.Usage, caps.OutputReportByteLength);
		say(line);
#endif
		if (a.VendorID == 0x054c && (a.ProductID == 0x0ce6 || a.ProductID == 0x0df2) && caps.UsagePage == 1 && caps.Usage == 5)
			length = caps.OutputReportByteLength;
	}
	CloseHandle(h);
	return length;
}

static void look() {
	let_go();
	GUID hid;
	HidD_GetHidGuid(&hid);
	HDEVINFO all = SetupDiGetClassDevsW(&hid, nullptr, nullptr, DIGCF_PRESENT | DIGCF_DEVICEINTERFACE);
	if (all != INVALID_HANDLE_VALUE) {
		SP_DEVICE_INTERFACE_DATA one = {};
		one.cbSize = sizeof(one);
		for (DWORD i = 0; pad == INVALID_HANDLE_VALUE && SetupDiEnumDeviceInterfaces(all, nullptr, &hid, i, &one); i++) {
			alignas(8) BYTE room[2048];
			auto *detail = (SP_DEVICE_INTERFACE_DETAIL_DATA_W *)room;
			detail->cbSize = sizeof(*detail);
			if (!SetupDiGetDeviceInterfaceDetailW(all, &one, detail, sizeof(room), nullptr, nullptr)) continue;
			report_length = output_length(detail->DevicePath);
			if (report_length > 0)
				pad = CreateFileW(detail->DevicePath, GENERIC_READ | GENERIC_WRITE, FILE_SHARE_READ | FILE_SHARE_WRITE, nullptr, OPEN_EXISTING, FILE_FLAG_OVERLAPPED, nullptr);
		}
		SetupDiDestroyDeviceInfoList(all);
	}
	say(pad == INVALID_HANDLE_VALUE ? "N\n" : report_length >= 78 ? "B\n" : "U\n");
}

// Windows will immer so viele Bytes, wie der längste Bericht des Geräts hat
static bool send(std::string bytes) {
	if (pad == INVALID_HANDLE_VALUE || bytes.empty()) return true;
	if (bytes.size() < report_length) bytes.resize(report_length);
	OVERLAPPED o = {};
	o.hEvent = CreateEventW(nullptr, TRUE, FALSE, nullptr);
	DWORD n = 0;
	bool ok = WriteFile(pad, bytes.data(), (DWORD)bytes.size(), nullptr, &o) || GetLastError() == ERROR_IO_PENDING;
	if (ok && WaitForSingleObject(o.hEvent, 500) != WAIT_OBJECT_0) CancelIo(pad);   // Funkloch oder abgezogen
	ok = ok && GetOverlappedResult(pad, &o, &n, TRUE);
	CloseHandle(o.hEvent);
	return ok;
}

static std::string bytes_of(const std::string &line) {
	std::string out;
	for (size_t i = 0; i + 3 < line.size(); i++)
		if (line[i] == '\\') {
			out += (char)((line[i + 1] - '0') * 64 + (line[i + 2] - '0') * 8 + line[i + 3] - '0');
			i += 3;
		}
	return out;
}

int WINAPI WinMain(HINSTANCE, HINSTANCE, LPSTR, int) {
	HANDLE in = GetStdHandle(STD_INPUT_HANDLE);
	if (GetFileType(in) != FILE_TYPE_PIPE || GetFileType(GetStdHandle(STD_OUTPUT_HANDLE)) != FILE_TYPE_PIPE) {
		MessageBoxW(nullptr, L"Dieses Programm gehört zu Group P und steuert die Trigger deines PS5-Controllers.\nDas Spiel startet es selbst.", L"Group P", MB_ICONINFORMATION);
		return 0;
	}
	std::string line, last;
	char block[4096];
	DWORD n;
	while (ReadFile(in, block, sizeof(block), &n, nullptr) && n > 0)
		for (DWORD i = 0; i < n; i++) {
			if (block[i] != '\n') {
				if (line.size() < 4096) line += block[i];
				continue;
			}
			if (line[0] == '?') look();
			else if (line[0] == 'z') last = bytes_of(line);
			else {
#ifdef PROBE
				std::string b = bytes_of(line);
				char text[24];
				wsprintfA(text, "= %d %d %d\n", (int)b.size(), (BYTE)b[0], (BYTE)b[b.size() - 1]);
				say(text);
#endif
				if (!send(bytes_of(line))) {
					let_go();
					say("N\n");
				}
			}
			line.clear();
		}
	send(last);
	let_go();
	return 0;
}
