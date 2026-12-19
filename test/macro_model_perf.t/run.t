Repeated .dv redefinition ID reuse, sorted macro line operations and self-modification, and .xd closes updates.

  $ cat > in.gml <<'EOF'
  > .ms on
  > .* Repeated .dv redefinition reuses variable slots cleanly
  > .dv v font hi1 /first
  > .dv v font hi1 /second
  > .dv v font hi2 /third
  > Var: &v.
  > .* Out-of-order macro subscripts, append, deletion, value lookup, and self-modification
  > .dm m(20) /.ty step-20/
  > .dm m(5) @.ty step-5;.dm m(15) /.ty step-15/;.dm m(20) off;.dm m(30) /...target .ty jumped-30/@
  > .dm m(10) /.ty step-10/
  > .dm m(25) /.go target/
  > .dm m(10) a
  > .ty line10=[&a.]
  > .m
  > .* .xd closes tracking when redefining an element model
  > .gs tag on
  > .dc gml : :e
  > .gs rules (noatt)
  > .dm box
  > .dm p
  > .dm q
  > .xd q closes=p
  > :box.:p.one:q.two:eq.:ebox.
  > :box.:p.clean-close:ebox.
  > .* Redefine q without closes=p: p is no longer implicitly closable
  > .xd q
  > :box.:p.warn-close:ebox.
  > EOF
  $ gml in.gml
  line10=[.ty step-10]
  step-5
  step-10
  step-15
  jumped-30/@
  in.gml:27: warning: element p implicitly closed by end tag :ebox
  <?xml version="1.0" encoding="UTF-8"?>
  <gml:doc xmlns:gml="urn:x-gml:canonical">Var: <gml:dv name="v" font="hi2" text="third" break="no"/>
  <box><p>one</p><q>two</q></box>
  <box><p>clean-close</p></box>
  <box><p>warn-close</p></box>
  </gml:doc>
  [4]
