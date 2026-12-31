// GroupP-Radio.exe: sagt dem Spiel, welches Lied in Spotify, im Browser oder einem anderen Player läuft, und schaltet
// dort weiter. Fragt nur Windows (dieselbe Stelle, aus der die Medientasten kommen), kein Internet, keine Konten.
// Läuft nur, solange im Spiel AUX gewählt ist: scripts/audio/player_link.gd startet das Programm und spricht über
// Ein- und Ausgabe. Schließt das Spiel die Leitung, beendet es sich.
//   Ausgabe, nur bei Änderung, UTF-8:  P|S <Tab> Interpret <Tab> Titel   (P = läuft, S = Pause)   oder   N (kein Player)
//   Eingabe, je ein Zeichen:           n = nächstes Lied, p = voriges, a = abspielen, s = Pause
// Bauen: tools/radio/build.py. MinGW kennt diese Schnittstelle nicht, deshalb stehen ihre Tabellen hier von Hand.
#include <windows.h>
#include <roapi.h>
#include <winstring.h>
#include <asyncinfo.h>
#include <string>

#define FN virtual HRESULT STDMETHODCALLTYPE
struct AsyncOp : IInspectable { FN put_Completed(void *) = 0; FN get_Completed(void **) = 0; FN GetResults(void *) = 0; };
struct Session;
struct Sessions : IInspectable { FN GetAt(UINT32, Session **) = 0; FN get_Size(UINT32 *) = 0; };
struct Manager : IInspectable { FN GetCurrentSession(Session **) = 0; FN GetSessions(Sessions **) = 0; };
struct Statics : IInspectable { FN RequestAsync(AsyncOp **) = 0; };
struct Media : IInspectable { FN get_Title(HSTRING *) = 0; FN get_Subtitle(HSTRING *) = 0; FN get_AlbumArtist(HSTRING *) = 0; FN get_Artist(HSTRING *) = 0; };
struct Playback : IInspectable { FN get_Controls(void **) = 0; FN get_PlaybackStatus(INT32 *) = 0; };
struct Session : IInspectable {
	FN get_SourceAppUserModelId(HSTRING *) = 0; FN TryGetMediaPropertiesAsync(AsyncOp **) = 0; FN GetTimelineProperties(void **) = 0; FN GetPlaybackInfo(Playback **) = 0;
	FN TryPlayAsync(AsyncOp **) = 0; FN TryPauseAsync(AsyncOp **) = 0; FN TryStopAsync(AsyncOp **) = 0; FN TryRecordAsync(AsyncOp **) = 0; FN TryFastForwardAsync(AsyncOp **) = 0;
	FN TryRewindAsync(AsyncOp **) = 0; FN TrySkipNextAsync(AsyncOp **) = 0; FN TrySkipPreviousAsync(AsyncOp **) = 0;
};
static const IID IID_Statics = {0x2050c4ee, 0x11a0, 0x57de, {0xae, 0xd7, 0xc9, 0x7c, 0x70, 0x33, 0x82, 0x45}};
static const IID IID_Info = {0x00000036, 0, 0, {0xc0, 0, 0, 0, 0, 0, 0, 0x46}};
enum { PLAYING = 4, PAUSED = 5 };

template <class T> struct Ref {   // gibt sich selbst wieder frei
	T *p = nullptr;
	Ref() {}
	Ref(const Ref &) = delete;
	~Ref() { clear(); }
	void clear() { if (p) p->Release(); p = nullptr; }
	T **out() { clear(); return &p; }
	T *operator->() { return p; }
	explicit operator bool() const { return p; }
};

static HANDLE wake;
static volatile LONG command = 0;
static volatile LONG closed = 0;   // Leitung zu, das Spiel braucht uns nicht mehr

// Auf eine angestoßene Abfrage warten, höchstens 2 s
static bool done(AsyncOp *op) {
	Ref<IAsyncInfo> info;
	if (!op || FAILED(op->QueryInterface(IID_Info, (void **)info.out()))) return false;
	for (int i = 0; i < 400; i++) {
		AsyncStatus s = AsyncStatus::Started;
		if (FAILED(info->get_Status(&s))) return false;
		if (s != AsyncStatus::Started) return s == AsyncStatus::Completed;
		Sleep(5);
	}
	return false;
}

static std::string utf8(HSTRING h) {
	UINT32 n = 0;
	const wchar_t *w = WindowsGetStringRawBuffer(h, &n);
	std::string s(WideCharToMultiByte(CP_UTF8, 0, w, n, nullptr, 0, nullptr, nullptr), 0);
	WideCharToMultiByte(CP_UTF8, 0, w, n, &s[0], (int)s.size(), nullptr, nullptr);
	for (char &c : s) if ((unsigned char)c < 32) c = ' ';
	WindowsDeleteString(h);
	return s;
}

static int status_of(Session *s) {
	Ref<Playback> info;
	INT32 v = 0;
	if (FAILED(s->GetPlaybackInfo(info.out())) || !info || FAILED(info->get_PlaybackStatus(&v))) return 0;
	return v;
}

static bool renew(Statics *statics, Ref<Manager> &m) {
	Ref<AsyncOp> op;
	Ref<Manager> fresh;
	if (FAILED(statics->RequestAsync(op.out())) || !done(op.p) || FAILED(op->GetResults(fresh.out())) || !fresh) return false;
	m.clear();
	m.p = fresh.p;
	fresh.p = nullptr;
	return true;
}

// Der Player, um den es geht: was gerade spielt, sonst der zuletzt benutzte
static int pick(Manager *m, Ref<Session> &best) {
	int state = 0;
	if (SUCCEEDED(m->GetCurrentSession(best.out())) && best) state = status_of(best.p);
	if (state == PLAYING) return state;
	Ref<Sessions> all;
	UINT32 n = 0;
	if (FAILED(m->GetSessions(all.out())) || !all || FAILED(all->get_Size(&n))) return state;
	for (UINT32 i = 0; i < n; i++) {
		Ref<Session> s;
		if (FAILED(all->GetAt(i, s.out())) || !s) continue;
		int now = status_of(s.p);
		if (now == PLAYING || (now == PAUSED && state != PAUSED)) {
			best.clear();
			best.p = s.p;
			s.p = nullptr;
			state = now;
			if (now == PLAYING) break;
		}
	}
	return state;
}

// Leer = gerade keine brauchbare Antwort: Zwischen zwei Liedern ist kurz kein Titel da, und ein geschlossener Player
// antwortet nicht mehr, obwohl Windows ihn noch führt
static std::string line_of(Session *s, int state) {
	if (!s || (state != PLAYING && state != PAUSED)) return "N\n";
	Ref<AsyncOp> op;
	Ref<Media> media;
	if (FAILED(s->TryGetMediaPropertiesAsync(op.out())) || !done(op.p) || FAILED(op->GetResults(media.out())) || !media) return "";
	HSTRING artist = nullptr, title = nullptr;
	media->get_Artist(&artist);
	media->get_Title(&title);
	std::string a = utf8(artist), t = utf8(title);
	return a.empty() && t.empty() ? "" : (state == PLAYING ? "P\t" : "S\t") + a + "\t" + t + "\n";
}

static DWORD WINAPI listen(void *) {
	char c;
	DWORD n;
	while (ReadFile(GetStdHandle(STD_INPUT_HANDLE), &c, 1, &n, nullptr) && n == 1)
		if (c > ' ') {
			InterlockedExchange(&command, c);
			SetEvent(wake);
		}
	InterlockedExchange(&closed, 1);
	SetEvent(wake);
	Sleep(3000);
	ExitProcess(0);   // falls ein Player nicht antwortet
}

int WINAPI WinMain(HINSTANCE, HINSTANCE, LPSTR, int) {
	HANDLE out = GetStdHandle(STD_OUTPUT_HANDLE);
	if (GetFileType(GetStdHandle(STD_INPUT_HANDLE)) != FILE_TYPE_PIPE || GetFileType(out) != FILE_TYPE_PIPE) {
		MessageBoxW(nullptr, L"Dieses Programm gehört zu Group P und zeigt im Autoradio, welches Lied bei dir läuft.\nDas Spiel startet es selbst, wenn du AUX wählst.", L"Group P", MB_ICONINFORMATION);
		return 0;
	}
	wake = CreateEventW(nullptr, FALSE, FALSE, nullptr);
	CreateThread(nullptr, 0, listen, nullptr, 0, nullptr);
	RoInitialize(RO_INIT_MULTITHREADED);
	const wchar_t *name = L"Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager";
	HSTRING id = nullptr;
	WindowsCreateString(name, (UINT32)wcslen(name), &id);
	Ref<Statics> statics;
	Ref<Manager> manager;
	DWORD n;
	if (FAILED(RoGetActivationFactory(id, IID_Statics, (void **)statics.out())) || !renew(statics.p, manager)) {
		WriteFile(out, "X\n", 2, &n, nullptr);   // Windows zu alt (vor 1809) oder gesperrt
		return 1;
	}
	std::string last;
	int silent = 0;   // so oft kam nacheinander nichts Brauchbares
	while (true) {
		Ref<Session> s;
		int state = pick(manager.p, s);
		if ((state != PLAYING || silent) && renew(statics.p, manager)) state = pick(manager.p, s);   // später gestartete Player stehen nur in einer frischen Liste
		LONG c = InterlockedExchange(&command, 0);
		if (c && s) {
			Ref<AsyncOp> op;
			if (c == 'n') s->TrySkipNextAsync(op.out());
			else if (c == 'p') s->TrySkipPreviousAsync(op.out());
			else if (c == 'a') s->TryPlayAsync(op.out());
			else if (c == 's') s->TryPauseAsync(op.out());
			done(op.p);
			continue;
		}
		if (closed) return 0;   // erst nach dem letzten Befehl, sonst ginge die Pause beim Umschalten verloren
		std::string line = line_of(s.p, state);
		silent = line.empty() ? silent + 1 : 0;
		if (silent > 3) line = "N\n";
		if (!line.empty() && line != last) {
			if (!WriteFile(out, line.data(), (DWORD)line.size(), &n, nullptr)) return 0;
			last = line;
		}
		WaitForSingleObject(wake, 400);
	}
}
