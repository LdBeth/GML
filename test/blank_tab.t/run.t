SH35-0070-07 blank (X'40') vs tab (X'05') and Type 1 leading blanks.

  $ cat > in.gml <<'EOF'
  > .ms on
  > .dm ce2 /.ty HIT-CE2/
  > .* Tab does not end a macro name (LR p.53, p.113); falls back to 2-char .ce
  > .ur .ce2&$TAB.not-macro
  > .se bp 'abc
  > .* Trailing blanks stripped on unclosed qstring, trailing tabs kept (LR p.337)
  > .ur .se q1 'hi&$TAB.
  > .ur .se q2 = 'by&$TAB.
  > .ty q1=[&q1.] len=&L'&q1. q2=[&q2.] len=&L'&q2.
  > .* Tab does not terminate a symbol reference (LR p.338)
  > .ur .ty sym=[&bp&$TAB.x]
  > .* Type 1 leading X'40' blanks are stripped, leading tab is kept (LR p.56, p.95 r2, p.231)
  > .ce    centered line
  > .ur .ce &$TAB.tabbed center
  > .ur .ce &$TAB.
  > .li    .sp 2
  > .h1    Heading text
  > .ur .h2 &$TAB.Tabbed head
  > .pt    .pa
  > .ur .pt &$TAB.Tabbed toc
  > .* .th/.el strip leading X'40' blanks while preserving a leading tab (LR p.395)
  > .if 1 eq 1
  > .th    .ty after-th-cw
  > .ur .th   &$TAB.after-th
  > .* .me keeps a tab-only remainder
  > .dm tabme /.ur .me &$TAB./
  > .tabme
  > .* GML tag and attributes: tab is not a blank delimiter (LR p.186)
  > .gs tag on
  > .dc gml : :e
  > .dm p
  > .dm a /.xa a=&*/
  > .aa p (att)
  > .ur :p a=1&$TAB.2.body
  > :ep.
  > .tc /
  > EOF
  $ gml in.gml
  q1=[hi	] len=3 q2=[by	] len=3
  sym=[&bp	x]
  after-th-cw
  in.gml:34: warning: tag :p: value of a=1	2 should be quoted (LR p.186)
  <?xml version="1.0" encoding="UTF-8"?>
  <gml:doc xmlns:gml="urn:x-gml:canonical"><gml:lines word="ce" n="1" break="yes">2	not-macro</gml:lines>
  <gml:lines word="ce" n="1" break="yes">centered line</gml:lines>
  <gml:lines word="ce" n="1" break="yes">	tabbed center</gml:lines>
  <gml:lines word="ce" n="1" break="yes">	</gml:lines>
  .sp 2
  <gml:h level="1" break="yes"><gml:tcmark anchor="gml.tc.1" break="no"/>Heading text</gml:h>
  <gml:h level="2" break="yes"><gml:tcmark anchor="gml.tc.2" break="no"/>	Tabbed head</gml:h>
  <gml:tcmark anchor="gml.tc.3" break="no"/><gml:tcmark anchor="gml.tc.4" break="no"/>	after-th
  	
  <p a="1&#9;2">body
  </p><gml:tc action="begin" break="yes"/><gml:sk n="1" unit="line" break="yes"/><gml:tcentry level="1" text="Heading text" dot="yes" anchor="gml.tc.1" break="yes"/><gml:tcentry level="2" text="&#9;Tabbed head" dot="yes" anchor="gml.tc.2" break="yes"/><gml:tcentry level="pt" text=".pa" dot="yes" anchor="gml.tc.3" break="yes"/><gml:tcentry level="pt" text="&#9;Tabbed toc" dot="yes" anchor="gml.tc.4" break="yes"/><gml:tc action="end" break="yes"/></gml:doc>
  [4]
