# Spiewnik - Arkadia / Mudlet

**Wersja: 1.1.0**

Spiewnik to plugin dla klienta Mudlet, ktory umozliwia tworzenie, przechowywanie
i automatyczne spiewanie piesni w Arkadii. Kazda piesn jest osobnym plikiem
tekstowym, a jej wersy sa wysylane do gry z konfigurowalnymi odstepami.
Plugin obsluguje rowniez nucenie, gwizdanie i wykrzykiwanie tekstu.

Piesni mozna tworzyc i edytowac bezposrednio w Mudlecie, korzystajac
z wbudowanego notatnika. Plugin nie odtwarza dzwieku - wysyla komendy do gry.

## Instalacja

1. Otworz **Package Manager** w Mudlecie (Alt+O).
2. Wybierz **Install New Package**.
3. Wskaz plik `spiewnik-v1.1.0.mpackage`.
4. Wpisz `/spiewnik`.

Alternatywnie mozna wkleic zawartosc `spiewnik.lua` do nowego skryptu
w edytorze Mudleta. Nie instaluj obu wariantow jednoczesnie.

Plugin wymaga Mudleta 4.11 lub nowszego. Wbudowany notatnik wymaga wersji
4.21 lub nowszej (Geyser.TextEdit). W starszych wersjach plugin sprobuje
otworzyc plik w domyslnej aplikacji systemowej.

Przed aktualizacja odinstaluj poprzednia wersje pluginu.
Pliki piesni pozostana w dotychczasowym katalogu.

## Polecenia

| Polecenie | Opis |
| --- | --- |
| `/spiewnik` | Wyswietla liste piesni i pomoc. |
| `/spiewnik lista` | Wyswietla wszystkie dostepne piesni. |
| `/spiewnik spiewaj` | Wyswietla liste do wyboru piesni. |
| `/spiewnik spiewaj <nazwa>` | Rozpoczyna spiewanie wybranej piesni. |
| `/spiewnik stworz [nazwa]` | Otwiera notatnik z szablonem nowej piesni. Nazwa jest opcjonalna. |
| `/spiewnik edytuj <nazwa>` | Otwiera istniejaca piesn w notatniku. |
| `/spiewnik edytuj` | Wyswietla liste piesni do wyboru. |
| `/spiewnik stop` | Natychmiast zatrzymuje dalsze wysylanie wersow. |
| `/spiewnik status` | Pokazuje aktualna piesn oraz postep spiewania. |
| `/spiewnik folder` | Pokazuje sciezke i probuje otworzyc katalog piesni. |
| `/spiewnik edytor` | Przywraca okno rozpoczetego szkicu. |
| `/spiewnik anuluj` | Porzuca otwarty szkic bez zapisywania. |
| `/spiewnik pomoc` | Wyswietla pomoc. |

Piesn mozna wybrac po numerze na liscie, nazwie pliku (z rozszerzeniem
lub bez niego) albo tytule. Na liscie dostepne sa rowniez klikalne akcje
`[spiewaj]` i `[edytuj]`.

Przyklady:

```text
/spiewnik spiewaj 1
/spiewnik spiewaj straznik
/spiewnik stworz ballada
/spiewnik edytuj straznik.txt
```

## Format piesni

Kazda piesn jest osobnym plikiem `.txt` lub `.md`. Format przypomina Markdown.

Przykladowy plik:

```text
# Gdybym byl Straznikiem!

@tempo 1.4
@zwrotka 2.4

## Zwrotka 1
!zanuc radosnie

Gdybym tylko byl Straznikiem,
Szedlbym w tunel z glosnym krzykiem.
Kazdy cios bym sparowal,
Pol druzyny uratowal!

## Refren
!zagwizdz melodyjnie
Hej, zaslaniam! Hej, paruje!
Resztki zdrowia inwestuje!
Oni bija, ja obrywam,
Tak to chwale swa zdobywam!

@pauza 3
!krzyknij POTEGA STRAZNIKA!
```

### Skladnia

| Zapis | Dzialanie |
| --- | --- |
| `# Tytul` | Tytul piesni, wyswietlany na liscie. Nie jest wysylany do gry. |
| `## Zwrotka` | Naglowek sekcji, niewysylany do gry. Wprowadza przerwe przed nastepnym wersem. |
| Zwykly tekst | Kazda linia jest wysylana jako `powiedz <tekst>`. |
| Pusta linia | Wprowadza przerwe miedzy sekcjami. |
| `@tempo 1.4` | Odstep miedzy wersami (domyslnie 1,4 s). |
| `@zwrotka 2.4` | Odstep miedzy sekcjami (domyslnie 2,4 s). |
| `@pauza 3` | Jednorazowe opoznienie przed nastepnym poleceniem. |
| `!zanuc radosnie` | Wykonuje komende nucenia. |
| `!zagwizdz melodyjnie` | Wykonuje komende gwizdania. |
| `!powiedz Tekst` | Wypowiada wskazany tekst. |
| `!krzyknij Tekst` | Wykrzykuje wskazany tekst. |
| `<!-- komentarz -->` | Jednoliniowy komentarz, niewysylany do gry. |

Opoznienia podaje sie w sekundach (zakres od 0,6 do 120).
Mozna uzywac kropki lub przecinka jako separatora dziesietnego.
Przerwa miedzy zwrotkami zastepuje zwykly odstep, a `@pauza` ma pierwszenstwo
przed obydwoma.

## Notatnik

Komendy `/spiewnik stworz` i `/spiewnik edytuj` otwieraja wielowierszowe pole
tekstowe, w ktorym mozna swobodnie edytowac cala piesn, wklejac tekst,
zaznaczac fragmenty i cofac zmiany. Enter wstawia nowa linie.

- **Sprawdz** - weryfikuje skladnie oraz pokazuje liczbe wersow i szacowany czas.
- **Zapisz** - sprawdza poprawnosc, zapisuje piesn i zamyka okno.
- **Anuluj** - porzuca szkic bez zapisywania.

Polskie znaki diakrytyczne sa automatycznie zamieniane na odpowiedniki ASCII w zapisywanym tekscie,
wysylanych wersach, tytulach i komunikatach pluginu. Istniejace pliki nie sa
samoczynnie nadpisywane; zapis z notatnika utrwala tekst bez polskich znakow.

W starszej wersji Mudleta nowa piesn jest tworzona jako plik szablonu,
a edycja odbywa sie w aplikacji systemowej. Jesli aplikacja nie pozwala
na edycje, otworz plik z katalogu wskazanego przez `/spiewnik folder`.

## Przechowywanie i konfiguracja

Domyslnie piesni sa zapisywane w katalogu aktualnego profilu Mudleta:

```text
<profil Mudleta>/spiewnik/
    straznik.txt
    ballada.txt
    piesn-biesiadna.md
```

Przy pierwszym uruchomieniu plugin tworzy przykladowa piesn `straznik.txt`.

Pliki mozna dodawac lub edytowac poza Mudletem. Zmiany sa wykrywane przy
kolejnym wyswietleniu listy lub wybraniu piesni - bez restartu klienta.

Opcjonalnie mozna ustawic konfiguracje przed uruchomieniem skryptu:

```lua
SpiewnikConfig = {
    folder = "/sciezka/do/piesni",
    externalEditor = false
}
```

- `folder` - niestandardowy katalog piesni; katalog nadrzedny musi istniec.
- `externalEditor = true` - wymusza korzystanie z aplikacji systemowej.

## Dodatkowe informacje

- W danej chwili mozna spiewac tylko jedna piesn.
- Rozlaczenie z gra automatycznie przerywa spiewanie.
- Plugin korzysta z jednego aktywnego timera i nie skanuje dysku w tle.
- Maksymalny rozmiar pliku to 128 KB, a maksymalna liczba wysylanych
  wersow lub polecen jednej piesni to 300.
- Pliki piesni nie pozwalaja wykonywac kodu Lua. Dozwolone sa wylacznie
  opisane wyzej polecenia RP.