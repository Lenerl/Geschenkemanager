# Geschenk-Manager (ISEF01 – Projekt Software Engineering)

Webanwendung zur Verwaltung von Personen, Anlässen, Geschenkideen, Aufgaben und Geschenkhistorie inklusive E-Mail-Erinnerungen und Vorschlagskatalog.

## Lokaler Start des Prototyps
1. Repository klonen oder herunterladen.
2. `index.html` direkt in einem aktuellen Browser öffnen oder über einen lokalen Webserver (z. B. VS Code Live Server) starten.
3. Im aktuellen Prototypstand werden Daten lokal im Browser (`localStorage`) gespeichert.

## Struktur des Repositories
- `index.html`: Frontend-Prototyp
- `supabase/migrations/`: SQL-Migrationen und Zugriffsregeln (RLS)
- `supabase/functions/`: Edge Functions (TypeScript)
- `docs/`: Technische Dokumentation, Testfälle und Testprotokolle
