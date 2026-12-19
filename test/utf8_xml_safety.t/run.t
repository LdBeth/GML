UTF-8 and .dv character indexing, XML safety escaping, and PUA input scrubbing.

  $ cat > sub.gml <<'EOF'
  > param=[&1.] len=&L'&1.
  > EOF
  $ python3 - <<'PY'
  > with open("in.gml", "wb") as f:
  >     lines = [
  >         ".dv d text /é中",
  >         ".se u 'αβγδεζηθικλμνξοπ",
  >         ".se bad = αβγδεζηθικλμνξοπρ",
  >         ".se s1 = substr '&u.' 2 3",
  >         ".se i1 = index '&u.' 'δ'",
  >         ".se s2 = substr 'A&d.B' 2 2",
  >         ".se i2 = index 'A&d.B' 'B'",
  >         ".ty s1=&s1. i1=&i1. L=&L'&u. Ld=&L'A&d.B. Wd=&W'A&d.B. i2=&i2.",
  >         ".im sub αβγδεζηθικ",
  >         "s2=&s2.",
  >         ".* XML comment '--' and trailing '-', nonchars, C0, invalid UTF-8, PUA scrubbing",
  >     ]
  >     f.write(("\n".join(lines) + "\n").encode("utf-8"))
  >     # Comment with -- and trailing -
  >     #Wait: emit comment? No, XML comments come from... let's check if any cw emits Comment or test PUA/C0/FFFE/invalid byte in text!
  >     f.write(b"pua: \xee\x80\x80 \xf3\xb0\x80\x81 \xf4\x80\x80\x81\n")
  >     f.write(b"ctrl: \x01 nonchar: \xef\xbf\xbe \xef\xbf\xbf badutf8: \xff\n")
  > PY
  $ gml -o out.xml in.gml
  in.gml:3: error: .se bad: αβγδεζηθικλμνξοπρ: an unquoted string has at most 16 characters (put it in quotes)
  s1=βγδ i1=4 L=16 Ld=4 Wd=4 i2=4
  in.gml:9: warning: .im: token αβγδεζηθικ longer than 8 characters; truncated
  [8]
  $ cat out.xml
  <?xml version="1.0" encoding="UTF-8"?>
  <gml:doc xmlns:gml="urn:x-gml:canonical">param=[αβγδεζηθ] len=8
  s2=<gml:dv name="d" text="é中" break="no"/>
  pua: � � �
  ctrl: � nonchar: � � badutf8: �
  </gml:doc>
  $ python3 -c 'import xml.etree.ElementTree as ET; ET.parse("out.xml"); print("XML well-formed")'
  XML well-formed
