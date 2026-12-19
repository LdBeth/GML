Integer overflow protection, invalid hint suppression (.dh, .ju), and .su n under .li.

  $ cat > in.gml <<'EOF'
  > .* Oversized numbers in Units, Headctr, and Expr
  > .sp 999999999999999999999999999999
  > .gs hctr 999999999999999999999999999999
  > .se x = 999999999999999999999999999999 + 1
  > .se x = 4611686018427387903 + 10
  > .se x = 4611686018427387903 * 4
  > .* Invalid .dh levels and .ju operands must not emit hints
  > .dh 9 num
  > .dh nope num
  > .dh 999999999999999999999999999999 num
  > .ju sideways
  > .* .su n counts physical literal lines under .li
  > .se v 'YES
  > .su 2
  > .li 2
  > .sp &v.
  > .sp &v.
  > .su on
  > Done.
  > EOF
  $ gml in.gml
  in.gml:2: error: .sp: invalid space unit 999999999999999999999999999999
  in.gml:3: error: .gs hctr: invalid value 999999999999999999999999999999
  in.gml:4: warning: .se x: 999999999999999999999999999999: an integer in an expression must have fewer than 9 digits
  in.gml:4: error: .se x: bad expression '999999999999999999999999999999 + 1': 999999999999999999999999999999 is too large
  in.gml:5: warning: .se x: 4611686018427387903: an integer in an expression must have fewer than 9 digits
  in.gml:5: error: .se x: bad expression '4611686018427387903 + 10': the result is too large
  in.gml:6: warning: .se x: 4611686018427387903: an integer in an expression must have fewer than 9 digits
  in.gml:6: error: .se x: bad expression '4611686018427387903 * 4': the result is too large
  in.gml:8: error: .dh: head level 0 to 6 expected, not 9
  in.gml:9: error: .dh: head level 0 to 6 expected, not nope
  in.gml:10: error: .dh: head level 0 to 6 expected, not 999999999999999999999999999999
  in.gml:11: error: .ju: ON or OFF expected, not sideways
  <?xml version="1.0" encoding="UTF-8"?>
  <gml:doc xmlns:gml="urn:x-gml:canonical">.sp YES
  .sp &amp;v.
  Done.
  </gml:doc>
  [8]
