# $Id$
# Makefile for documentation
# NB parameters on commandline override values in this file

# build system
# win - windows
# nix - linux (SF server)
ifeq ($(WINDIR)$(windir),)
host=nix
else
host=win
endif
# what kind of doc to generate
# local - local documentation
# web - online help
usage=local

ifeq ($(host),win)
spf=..\\spf4
output=type
delete=del
tools_path=..\\tools\\doc\\
parts_path=$(tools_path)parts\\
else
spf=spf4
output=cat
delete=rm -f
tools_path=../tools/doc/
parts_path=$(tools_path)parts/
endif

ifeq ($(usage),local)
# this is default
html_vect_header=html_header_2
else
# this uses SF logo
html_vect_header=html_header_3
endif

ifeq ($(wildcard ../ac-lib3/.),)
  # The directory "ac-lib3" is absent (merged to "devel/~ac/lib")
  repo-name=spf4-utf8
else
  # The directory "ac-lib3" is present
  repo-name=spf
endif

docs = intro.ru.html intro.en.html readme.ru.html readme.en.html devel.ru.html devel.en.html src.ru.html ans.en.html

target: clean_mark $(docs)

clean_mark:
	$(delete) mark.new

%.html: css = intro.md.css

%.md: %.mdt
	echo perform: $< $@ > mdt2md.f
	$(spf) ../tools/doc/std.f mdt2md.f BYE
	$(delete) mdt2md.f

params-of-devel-xsl = --stringparam usage $(usage) --stringparam repo-name $(repo-name)
devel.%.html: $(tools_path)devel.xsl devel.xml
	xsltproc --stringparam lang $*  $(params-of-devel-xsl)  $^ > $@
	echo $@ >> mark.new

%.html: %.md
	$(output) $(parts_path)html_header_1 > $@
	$(output) $(css) >> $@
	$(output) $(parts_path)$(html_vect_header) >> $@
	perl $(tools_path)Markdown.pl $(patsubst %.html,%.md,$@) >> $@
	$(output) $(parts_path)html_footer >> $@
	echo $@ >> mark.new

clean:
	$(delete) $(docs)
	$(delete) mark.new
