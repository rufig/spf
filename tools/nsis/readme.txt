Инструкция по сборке дистрибутива SPF
=====================================

Последнее обновление: 2009-09-24

## Что надо:

* свежую чистую рабочую копию CVS репозитория. Без лишних файлов.
* jpf375c.exe
* GNU make <https://www.mingw-w64.org/downloads/> <https://www.gnu.org/software/make/>
* 7-zip <https://7-zip.org/>
* WinRAR <https://www.rarlab.com/>
* xsltproc (libxslt) <https://zlatkovic.com/libxml.en.html>

Для сборки полного дистра также :

* NSIS <https://nsis.sourceforge.io/Main_Page>
* upx (не обязательно) <https://upx.github.io/>
* perl <https://www.perl.org/>

## Для чего нужен perl и xsltproc?

Для того чтобы конвертнуть доку из markdown в html.
Markdown это простая разметка(подобно Wiki) текстовых файлов.
Этот файл в частности набран в разметке markdown. Для конвертации
используется perl-скрипт.

Официальный сайт Markdown - <https://markdown.org/>

XSLT процессор нужен для конвертации списка библиотек docs/devel.xml в html.

## Для сборки снапшота devel

1. Скопировать jpf375c.exe в корневой каталог рабочей копии.
2. В каталоге src выполнить compile.bat
3. Перейти в каталог tools/nsis.
4. Проверить(отредактировать) пути к makensis и winrar в Makefile
5. Дать команду make devel-snap

Всё.

## Для сборки инсталлятора

1. Скопировать jpf375c.exe в корневой каталог рабочей копии.
2. Скопировать содержимое spf4root в корневой каталог рабочей копии.
3. Скопировать html и сопутствующие файлы с https://web.archive.org/web/20100106002819/http://www.forth.org.ru/~yz/
   (например wget'ом) и положить в devel/~yz
4. Увеличить (если требуется) SPF-KERNEL-VERSION в
   src/spf.f
   src/win/res/spf.manifest
   src/win/res/spf.rc
   и удалить src/VERSION.SPF если есть (не должно быть!)
5. В каталоге src выполнить compile.bat
6. Перейти в каталог tools/nsis.
7. Проверить(отредактировать) пути к makensis и 7z в Makefile
8. Дать команду make > make.log
9. Изменённые файлы в src закоммитить на CVS

Всё.
