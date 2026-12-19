(* Formatting control words -> hints.

   Formatting is not done here: a formatting control word becomes a hint
   node in the tree ([Tree.Hint (name, attrs)], serialized
   [<gml:NAME .../>]) for the backends.  The rules (plan, "Design
   decisions added after approval"):

   - A hint carries the NEW state explicitly: [.in +2] after [.in 3]
     gives [<gml:in left="5" unit="ch" delta="+2" break="yes"/>] (the
     absolute value, and the operand as written, normalised).  The state
     is kept in [Ctx.fmt].
   - Every hint has [break="yes|no"]: whether the word causes a break.
     The column below follows the Language Reference (SH35-0070-07,
     "LR"): Table 13 "Control Words That Cause a Break" (LR p.441) and
     the Notes of each entry.
   - Dimensions are normalised by [Units] into [n="2.5" unit="i"] (lists
     of positions into tokens such as ["1ch 45ch"]); nothing is
     converted to device units.
   - Words that count input lines ([.ce n], [.ri n], [.us n], [.up n],
     [.uc n], [.rc * c], [.rc n on/off]) do not leave the counting to the
     backends: the text of the lines they cover is wrapped in a
     [<gml:lines word="ce" n="2" ...>] scope ([Doc.scope]) carrying the
     state that applies inside it.  The operand forms are a number of
     lines, ON ... OFF (n="on"), or text on the control word line itself
     (one covered line).  Words that count OUTPUT lines are hints only:
     the FOR/AFTER distances of [.in]/[.ir] (LR p.210-211, counted from
     the first nonblank text line) and the next output line of [.il]/
     [.un] are measured by the backend that makes the lines (gml.tex).
   - [.h0]-[.h6] give an element [<gml:h level="n">text</gml:h>].
     [.fn on/off] and [.rh]/[.rf] definitions give elements too
     ([gml:fn], [gml:rh], [gml:rf]): they hold text of another flow.
     Rel 4: symbols in a running heading or footing are replaced when it
     is placed on the page, substitution being off while it is defined
     (LR p.312 r7, p.315 r7, p.316: "the value of the symbol at the time
     the page is started").  The definition is processed where it is
     defined, but a reference to a global user symbol in its text (a
     text line, the line of [.ce .ri .us .up .uc], a [.sx] field) is
     deferred ([Subst.deferred], [Doc.symref]): the element
     [<gml:symref name="NAME">value now</gml:symref>] (in a [.sx] field
     the value between U+E001 NAME U+E002 and U+E003), and wherever a
     symbol so referred to is set or removed afterwards the hint
     [<gml:symval name="NAME" value="..." break="no"/>] ([Ctx]) gives
     its new value at that point of the flow (as written, [&NAME], when
     removed).  The backend that places the heading uses the value in
     effect where the page starts, the value inside gml:symref before
     any change.  Other operands (.if .se .sk ...) take the value now.
     Its text is translated with the initial [.tr] table as changed
     inside it (LR p.404 r4, [Doc.tr_table]).
   - [.tr] (p.207) is not a hint: it sets the translate table that
     [Doc] applies to text entering the tree.  [.dv] (p.258) sets a
     symbol to a text variable, the hint [gml:dv] where it is used.  [.li] (literal mode) is input processing ([Interp]).
   - Words with no typesetting meaning (system, terminal, spelling
     words) are warned about once: "ignored device control word .xx".

   The table ([table], at the end) has one row per control word: its
   name, whether it breaks, its operand grammar, the nodes it puts in
   the tree (the last column below, declared in [N]: a state hint with
   the properties it sets, [P]) and the builder.

   | Word        | Break | Operands                         | Hint / attributes                         |
   |-------------|-------|----------------------------------|-------------------------------------------|
   | .br         | yes   |                                  | br                                        |
   | .lb .lt     | yes   | (implicit leading blank/tab)     | br                                        |
   | .bl         | yes   | (implicit blank line)            | sp n="1" unit="line"                      |
   | .nl         | -     | (implicit null line)             | none: cancels a continuation              |
   | .sp .sk     | yes   | [v] [a] [c]                      | sp/sk n unit [absolute] [conditional]     |
   | .ce .ri     | yes   | [n|on|off|text]                  | gml:lines word n                          |
   | .us .up .uc | no    | [n|on|off|text]                  | gml:lines word n                          |
   | .in .ir     | yes*  | [h] [[for] v1] [[after] v2] [nobreak] | in left/ir right unit [delta] [offset="0"] [temporary="yes" for for-unit] [after after-unit] |
   | .il .un     | yes   | h                                | il/un shift unit (signed, right positive) |
   | .of         | yes   | [h]                              | of offset unit [delta]                    |
   | .ll         | yes   | [h]                              | ll length unit [delta] | length="default" |
   | .fo         | yes   | [on|off|left|right|center|inside|outside] [extend|fold|trunc] | fo fill align overdraw |
   | .nf         | yes   | [on|off|left|...] [extend|...]   | nf fill align overdraw                    |
   | .ju         | yes   | [on|off]                         | ju fill align overdraw                    |
   | .pa         | yes   | [n|+n|-n|nostart] | odd|even [on|off] | pa [page] [side] [nostart] [mode]   |
   | .cp .cc     | yes   | [v]                              | cp/cc [n unit]                            |
   | .cb         | yes   |                                  | cb                                        |
   | .bx         | yes   | [off|can|new|set|...] positions  | bx [action] [spec]                        |
   | .hr         | yes   | [rule] h1|left [[to] h2|for l|right] ... | hr spec | repeat="yes"            |
   | .vr         | yes   | rule spec                        | vr spec                                   |
   | .kp         | yes*  | on|off|float|delay|inline|v[+v]  | kp mode [n unit]                          |
   | .fn         | no    | on|off|leader                    | element gml:fn [kind]                     |
   | .rh .rf     | yes   | [odd|even] on|off|cancel|sup|res|execute | element gml:rh/rf [page] / hint action [page] |
   | .dh         | no    | n options                        | dh level spec (NUM and TC options kept)   |
   | .tc         | yes   | [n] [title|/]                    | tc action=begin|end [reserve]; gml:h title; tcentry per entry |
   | .pt         | -     | text | .xx line                  | tcmark anchor (a .pt text line)           |
   | .h0-.h6     | yes   | text                             | gml:h element; tcmark anchor (TC levels)  |
   | .sx         | yes   | [f] [c] /left/fill/right/        | sx left fill right [fold] [center]        |
   | .tp .tb     | yes   | [add|del|clr|delete|set] stops   | tp/tb [action] stops                      |
   | .bf         | no    | [font...] [=]                    | bf font [restart]                         |
   | .pf         | no    |                                  | pf font | initial="yes"                   |
   | .df         | no    | name spec                        | df name spec                              |
   | .hy         | no    | [on|off] [options]               | hy [mode] [options]                       |
   | .hw         | no    | word                             | hw word                                   |
   | .rc         | no    | n c [font f], n on|off|on/off, * c, adjust [h] [left|right], align a | rc state code char [font] (sets rc) | rc adjust [side] | rc align; gml:lines word="rc" char [code] [font] |
   | .bc         | no    | on|off                           | bc mode                                   |
   | .ls         | yes*  | as written [nobreak]             | ls spec                                   |
   | .wz .pm     | yes   | as written                       | NAME spec                                 |
   | .sb .ws .es .is .ic .ud .pn .pl .pw .tm .bm | no | as written | NAME spec                    |
   | .cl .cd .sc .mc | yes | as written                     | NAME spec                                 |
   | .bc .fl     | no    | as written                       | NAME spec                                 |
   | .sa         | no    | [envname]                        | sa [name]                                 |
   | .re         | yes*  | [envname]                        | re [name], then the restoring hints       |
   | .tr         | -     | pairs of c|hh                    | (translate table)                         |
   | .dv         | -     | name [font f] [baseline b] /string | (symbol) dv name font baseline text (where used) |

   yes* : depends on the operands (NOBREAK, LR p.441; inline keeps,
   LR p.228; .re: whether the format mode or centring changes, p.309).
   The break column is LR Table 13 (p.441) and the Notes of the entries:
   .pa (p.276), .vr (p.423), .rh/.rf (p.314, p.310), .ls (p.237), .wz
   (p.434), .pm (p.284), .tb/.tp (p.374, p.401), .re (p.309).  [spec]
   is the operand list with each space-unit
   operand normalised to a token ("2" -> "2line" for .sp, "5ch" for
   .cl); the other numbers stay as written ([read_spec]): the factors of
   .ls/.ws/.es BY (".ls by 2"), the .wz/.pn/.fl/.bc operands, the
   column count of .cd. *)

open Ctx

let doc ctx = ctx.Ctx.doc
let fmt ctx = ctx.Ctx.fmt
let emit = Ctx.emit_hint

module N = Node.N

let tokens = Units.tokens
let lc = String.lowercase_ascii

let dim ctx cw axis s k =
  match Units.parse axis s with
  | Ok o -> k o
  | Error e -> Ctx.error ctx ".%s: %s" cw e

let amount_attrs (o : Units.operand) =
  [ ("n", Units.show_operand o); ("unit", o.value.unit) ]

let norm = Units.norm

(* How the operands of a word are read: [Dim axis] numbers are space
   units (p.44-46), normalised by [norm]; [Plain] numbers are kept as
   written (factors, counts, page numbers, line counts).  [lead] gives
   the readings of the first operands by position; a keyword of [after]
   changes the reading of the operands that follow it.  E.g. .ls
   (p.106, p.114): [normal v], [by f], [skip f f], [space f f], [text f
   f]; .ws/.es (p.92-93): [normal h], [by f]; .cd (p.130): [n] then
   positions. *)
type reading = Dim of Units.axis | Plain

let read_spec ?(lead = []) ?(after = []) start ops =
  let rec go mode lead acc = function
    | [] -> List.rev acc
    | w :: rest -> (
        match List.assoc_opt (lc w) after with
        | Some m -> go m [] (w :: acc) rest
        | None ->
            let r, lead =
              match lead with r :: l -> (r, l) | [] -> (mode, [])
            in
            let w' = match r with Dim a -> norm a w | Plain -> w in
            go mode lead (w' :: acc) rest)
  in
  String.concat " " (go start lead [] (tokens ops))

let spec axis ops = read_spec (Dim axis) ops

(* ---- line scopes ------------------------------------------------------------ *)

(* [n|on|off|text]: no operand is one line; 0 or OFF ends the scope. *)
let counted ?(attrs = []) ~brk word ctx ops =
  let open_n n =
    Doc.open_scope (doc ctx)
      (Doc.make_scope ~word ~n:(string_of_int n) ~brk attrs (Some n))
  in
  match lc (Scan.trim_spaces ops) with
  | "" -> open_n 1
  | "on" ->
      Doc.open_scope (doc ctx) (Doc.make_scope ~word ~n:"on" ~brk attrs None)
  | "off" -> ignore (Doc.close_scope (doc ctx) word)
  | s -> (
      match int_of_string_opt s with
      | Some 0 -> ignore (Doc.close_scope (doc ctx) word)
      | Some n when n > 0 -> open_n n
      | _ ->
          open_n 1;
          Ctx.push_text ctx (Scan.lstrip_spaces ops))

(* ---- indention ----------------------------------------------------------- *)

type side = {
  word : string;
  attr : string;
  get : Ctx.fmt -> Units.sum;
  set : Ctx.fmt -> Units.sum -> unit;
  set_tmp : Ctx.fmt -> Units.sum option -> unit;
}

let left_side =
  {
    word = "in";
    attr = "left";
    get = (fun f -> f.left);
    set = (fun f v -> f.left <- v);
    set_tmp = (fun f v -> f.left_tmp <- v);
  }

let right_side =
  {
    word = "ir";
    attr = "right";
    get = (fun f -> f.right);
    set = (fun f v -> f.right <- v);
    set_tmp = (fun f v -> f.right_tmp <- v);
  }

let delta (o : Units.operand) sum =
  match o.sign with
  | None -> []
  | Some _ ->
      let u = match sum with [ (u, _) ] -> u | _ -> "" in
      [
        ( "delta",
          Units.show_operand o ^ if o.value.unit = u then "" else o.value.unit
        );
      ]

(* .in [h] [[FOR] v1] [[AFTER] v2] [NOBREAK] (LR p.210-212): absolute
   or relative to the permanent indention.  Without FOR the number after
   h is v1, without AFTER the number after v1 is v2 (r6, r7: ".in .7i
   1" is FOR 1).  v1 omitted or * is a permanent change; 0 a temporary
   one that lasts until another .in (the hint says the margin, the
   permanent indention a relative .in starts from is unchanged; the
   engine keeps it as [left_tmp] for &$IN and .sa/.re); any
   other v1 a temporary change for that distance: the margin is the
   permanent one plus the operand (r1), and the hint says
   temporary=yes.  v2 (0 or omitted: at once) is the distance before
   the change.
   FOR and AFTER are vertical distances of output (r1, r3): the hint
   carries them as given, for and for-unit, after and after-unit (a
   number of lines is unit=line), and the backend measures them (gml.tex counts;
   html.xsl makes a float of that height).  Nothing here counts
   lines: the engine state is the permanent indention and a temporary
   one until changed (&$IN, [Ctx.margin]).
   Any .in, temporary ones too, clears all offsets ("any .IN request
   clears all offsets", LR p.260; ".in" alone cancels .in and .of,
   p.211): the hint carries offset="0".  .ir does not (p.260 speaks of
   .IN only). *)
type duration = Permanent | Until_changed | For of Units.operand

let distance name = function
  | Some (o : Units.operand) ->
      [ (name, Units.show_operand o); (name ^ "-unit", o.value.unit) ]
  | None -> []

let indent side ctx ops =
  let cw = side.word in
  let kw w = List.mem (lc w) [ "for"; "after"; "nobreak" ] in
  let rec parse h v1 v2 nb = function
    | [] -> Ok (h, v1, v2, nb)
    | w :: rest when lc w = "nobreak" -> parse h v1 v2 true rest
    | w :: x :: rest when lc w = "for" && not (kw x) ->
        parse h (Some x) v2 nb rest
    | w :: x :: rest when lc w = "after" && not (kw x) ->
        parse h v1 (Some x) nb rest
    (* FOR or AFTER without its value: the defaults, permanent and at once *)
    | w :: rest when lc w = "for" -> parse h (Some "*") v2 nb rest
    | w :: rest when lc w = "after" -> parse h v1 (Some "0") nb rest
    | w :: rest when h = None && v1 = None && v2 = None ->
        parse (Some w) v1 v2 nb rest
    | w :: rest when v1 = None -> parse h (Some w) v2 nb rest
    | w :: rest when v2 = None -> parse h v1 (Some w) nb rest
    | w :: _ -> Error w
  in
  match parse None None None false (tokens ops) with
  | Error w -> Ctx.error ctx ".%s: unexpected operand %s" cw w
  | Ok (h, v1, v2, nb) ->
      let duration k =
        match v1 with
        | None | Some "*" -> k Permanent
        | Some s ->
            dim ctx cw Units.Vertical s (fun o ->
                k (if o.value.h = 0 then Until_changed else For o))
      in
      let after k =
        match v2 with
        | None -> k None
        | Some s ->
            dim ctx cw Units.Vertical s (fun o ->
                k (if o.value.h = 0 then None else Some o))
      in
      dim ctx cw Units.Horizontal (Option.value h ~default:"0") (fun o ->
          duration (fun dur ->
              after (fun after ->
                  let st = fmt ctx in
                  let perm = side.get st in
                  let margin, temp =
                    match dur with
                    | Permanent ->
                        let now = Units.apply perm o in
                        side.set st now;
                        side.set_tmp st None;
                        (now, [])
                    | Until_changed ->
                        let now =
                          Units.add perm o.value.unit (Units.signed o)
                        in
                        side.set_tmp st (Some now);
                        (now, [])
                    | For f ->
                        ( Units.add perm o.value.unit (Units.signed o),
                          ("temporary", "yes") :: distance "for" (Some f) )
                  in
                  let of_end =
                    if cw = "in" && st.offset <> Units.zero then begin
                      st.offset <- Units.zero;
                      [ ("offset", "0") ]
                    end
                    else []
                  in
                  emit ctx cw ~brk:(not nb)
                    (Units.attrs ~default:"ch" side.attr margin
                    @ delta o margin @ of_end @ temp @ distance "after" after))))

(* .il h / .un h: the next output line only, shifted "from the current
   margin (which includes any indent or offset values in effect)" (LR
   p.206 r1; p.416 r2): +h or h to the right and -h to the left for .il,
   the reverse for .un (r3: .un 5 = .il -5).  A sign is a direction,
   not an increment: successive ones without text, the last counts (r5;
   p.416 r3).  The hint il/un carries shift (signed, to the right) and
   unit; the backend adds the margin of that line, which only it knows
   (FOR/AFTER, .of), and finds the line: the next text, skip or space
   line triggers the word (p.206 r7, p.416 r4). *)
let one_line word sign ctx ops =
  dim ctx word Units.Horizontal
    (if Scan.trim_spaces ops = "" then "0" else ops)
    (fun o ->
      emit ctx word ~brk:true
        (Units.attrs ~default:"ch" "shift"
           (Units.add Units.zero o.value.unit (Units.signed o * sign))))

(* .of [h] (p.84) and .ll [h] (p.122). *)
let offset ctx ops =
  let st = fmt ctx in
  dim ctx "of" Units.Horizontal
    (if Scan.trim_spaces ops = "" then "0" else ops)
    (fun o ->
      let now = Units.apply st.offset o in
      st.offset <- now;
      emit ctx "of" ~brk:true
        (Units.attrs ~default:"ch" "offset" now @ delta o now))

let line_length ctx ops =
  let st = fmt ctx in
  if Scan.trim_spaces ops = "" then begin
    st.ll <- None;
    emit ctx "ll" ~brk:true [ ("length", "default") ]
  end
  else
    dim ctx "ll" Units.Horizontal ops (fun o ->
        match (o.sign, st.ll) with
        | Some _, None ->
            (* relative to the device default: left as a change *)
            emit ctx "ll" ~brk:true
              [
                ("length", "default");
                ("delta", Units.show_operand o ^ o.value.unit);
              ]
        | _ ->
            let now = Units.apply (Option.value st.ll ~default:Units.zero) o in
            st.ll <- Some now;
            emit ctx "ll" ~brk:true
              (Units.attrs ~default:"ch" "length" now @ delta o now))

(* ---- format mode ----------------------------------------------------------- *)

let mode_attrs = Ctx.mode_attrs
let aligns = [ "left"; "right"; "center"; "inside"; "outside" ]

(* .fo and .nf (p.71-76): [nf] is true for .nf. *)
let format nf ctx ops =
  let st = fmt ctx in
  let cw = if nf then "nf" else "fo" in
  let ws = List.map lc (tokens ops) in
  let ws =
    if List.exists (fun w -> w = "on" || w = "off" || List.mem w aligns) ws then
      ws
    else "on" :: ws
  in
  let ok =
    List.for_all
      (fun w ->
        match w with
        | "on" ->
            st.fill <- not nf;
            st.align <- (if nf then "left" else "justify");
            true
        | "off" ->
            st.fill <- nf;
            st.align <- (if nf then "justify" else "left");
            true
        | a when List.mem a aligns ->
            st.fill <- not nf;
            st.align <- a;
            true
        | "extend" | "fold" | "trunc" | "truncate" ->
            st.overdraw <- (if w = "truncate" then "trunc" else w);
            true
        | _ ->
            Ctx.error ctx ".%s: unknown operand %s" cw w;
            false)
      ws
  in
  if ok then emit ctx cw ~brk:true (mode_attrs st)

(* .ju on|off (p.72) *)
let justify ctx ops =
  let st = fmt ctx in
  let ok =
    match lc (Scan.trim_spaces ops) with
    | "" | "on" ->
        st.align <- "justify";
        true
    | "off" ->
        if st.align = "justify" then st.align <- "left";
        true
    | o ->
        Ctx.error ctx ".ju: ON or OFF expected, not %s" o;
        false
  in
  if ok then emit ctx "ju" ~brk:true (mode_attrs st)

(* ---- vertical space and ejects -------------------------------------------- *)

let space word ctx ops =
  let ws = tokens ops in
  let flags, amounts =
    List.partition (fun w -> List.mem (lc w) [ "a"; "c" ]) ws
  in
  let fl =
    List.map
      (fun w ->
        if lc w = "a" then ("absolute", "yes") else ("conditional", "yes"))
      flags
  in
  match amounts with
  | [] -> emit ctx word ~brk:true ([ ("n", "1"); ("unit", "line") ] @ fl)
  | [ a ] ->
      dim ctx word Units.Vertical a (fun o ->
          emit ctx word ~brk:true (amount_attrs o @ fl))
  | _ -> Ctx.error ctx ".%s: one amount expected" word

let conditional_eject word ctx ops =
  match tokens ops with
  | [] -> emit ctx word ~brk:true []
  | [ a ] ->
      dim ctx word Units.Vertical a (fun o ->
          emit ctx word ~brk:true (amount_attrs o))
  | _ -> Ctx.error ctx ".%s: one amount expected" word

(* .pa [n|+n|-n|NOSTART] | .pa ODD|EVEN [ON|OFF] (LR p.276): always a
   break ("causes a break and a section break"); it has no NOBREAK
   operand. *)
let page ctx ops =
  let ws = tokens ops in
  if List.exists (fun w -> lc w = "nobreak") ws then
    Ctx.error ctx ".pa: NOBREAK is not an operand of .pa; ignored"
  else
    emit ctx "pa" ~brk:true
      (List.map
         (fun w ->
           match lc w with
           | "odd" | "even" -> ("side", lc w)
           | "nostart" -> ("nostart", "yes")
           | "on" | "off" -> ("mode", lc w)
           | _ -> ("page", w))
         ws)

let keep ctx ops =
  match List.map lc (tokens ops) with
  | [] | [ "on" ] -> emit ctx "kp" ~brk:true [ ("mode", "on") ]
  | [ (("off" | "float" | "delay") as m) ] ->
      emit ctx "kp" ~brk:true [ ("mode", m) ]
  | [ "inline" ] -> emit ctx "kp" ~brk:false [ ("mode", "inline") ]
  | _ ->
      (* .kp v / .kp v + v: an inline keep of that depth, no break (p.198) *)
      emit ctx "kp" ~brk:false
        [ ("mode", "inline"); ("depth", spec Units.Vertical ops) ]

(* ---- generic ---------------------------------------------------------------- *)

let generic ?(read = spec Units.Horizontal) word ~brk ctx ops =
  emit ctx word ~brk
    (if Scan.trim_spaces ops = "" then [] else [ ("spec", read ops) ])

let vertical = spec Units.Vertical
let plain = read_spec Plain

let factors =
  [
    ("by", Plain);
    ("skip", Plain);
    ("space", Plain);
    ("text", Plain);
    ("all", Plain);
  ]

(* .ls (LR p.235-237): NORMAL v, INCREMENT v and EXTRA v are vertical
   amounts, BY f and the SKIP/SPACE/TEXT/ALL ranges factors *)
let line_spacing =
  read_spec (Dim Units.Vertical)
    ~after:
      ([
         ("normal", Dim Units.Vertical);
         ("increment", Dim Units.Vertical);
         ("extra", Dim Units.Vertical);
       ]
      @ factors)

(* .ls breaks unless NOBREAK is given (LR p.237) *)
let line_spacing_word ctx ops =
  let nb = List.exists (fun w -> lc w = "nobreak") (tokens ops) in
  generic ~read:line_spacing "ls" ~brk:(not nb) ctx ops

let word_spacing =
  read_spec (Dim Units.Horizontal)
    ~after:[ ("normal", Dim Units.Horizontal); ("by", Plain) ]

let columns = read_spec ~lead:[ Plain ] (Dim Units.Horizontal)

let box ctx ops =
  match tokens ops with
  | [] -> emit ctx "bx" ~brk:true [ ("action", "line") ]
  | w :: rest when List.mem (lc w) [ "off"; "can"; "new"; "set"; "add"; "char" ]
    ->
      emit ctx "bx" ~brk:true
        (("action", lc w)
        ::
        (if rest = [] then []
         else [ ("spec", spec Units.Horizontal (String.concat " " rest)) ]))
  | _ ->
      emit ctx "bx" ~brk:true
        [ ("action", "on"); ("spec", spec Units.Horizontal ops) ]

(* .tb [SET|ADD|CLR|DEL] stops (LR p.374), .tp [SET|ADD|DELETE] stops
   (p.401): both break; CLR and DELETE are action="del". *)
let tabs word ctx ops =
  let action w =
    match lc w with
    | ("add" | "set" | "del") as a -> Some a
    | "clr" when word = "tb" -> Some "del"
    | "delete" when word = "tp" -> Some "del"
    | _ -> None
  in
  match tokens ops with
  | [] when word = "tp" ->
      (* .tp alone clears the tab table (LR p.400: "Default: Clears the
         tab table") *)
      emit ctx word ~brk:true [ ("action", "set"); ("stops", "") ]
  | [] -> emit ctx word ~brk:true [ ("action", "reset") ]
  | w :: rest when action w <> None ->
      emit ctx word ~brk:true
        [
          ("action", Option.get (action w));
          ("stops", spec Units.Horizontal (String.concat " " rest));
        ]
  | _ ->
      emit ctx word ~brk:true
        [ ("action", "set"); ("stops", spec Units.Horizontal ops) ]

(* .hr [rulename] LEFT|h1 [[TO] h2 | FOR length | RIGHT] ... (LR
   p.192-193): a word that is a valid space unit is a displacement (r7),
   any other word but the keywords a rule name; a rule name needs at
   least one displacement; no operands repeat the previous rule (r6:
   repeat="yes", the backend knows the rule it drew). *)
let hrule ctx ops =
  let ws = tokens ops in
  let is_unit w =
    String.exists (fun c -> c >= '0' && c <= '9') w
    && Result.is_ok (Units.parse Units.Horizontal w)
  in
  let position w = is_unit w || List.mem (lc w) [ "left"; "right" ] in
  let rule w = not (position w || List.mem (lc w) [ "to"; "for" ]) in
  if ws = [] then emit ctx "hr" ~brk:true [ ("repeat", "yes") ]
  else if List.exists rule ws && not (List.exists position ws) then
    Ctx.error ctx ".hr %s: a rule name needs a horizontal displacement"
      (String.concat " " ws)
  else emit ctx "hr" ~brk:true [ ("spec", spec Units.Horizontal ops) ]

(* ---- fonts -------------------------------------------------------------------- *)

(* .bf [font...] [=] (LR p.75-77): the first usable font of the list;
   "=" restarts the current font when none is usable, without a message
   (restart="yes": the backend keeps the font quietly).  No font (".bf",
   or ".bf &$CHAR(2)" with a null value) restarts the current font: it
   is saved for a .pf and goes on. *)
let begin_font ctx ops =
  let st = fmt ctx in
  let ws = tokens ops in
  let fonts = List.filter (( <> ) "=") ws in
  let restart = List.mem "=" ws || fonts = [] in
  let font =
    if fonts <> [] then String.concat " " fonts
    else match st.fonts with f :: _ -> f | [] -> ""
  in
  st.fonts <- font :: st.fonts;
  emit ctx "bf" ~brk:false
    ((("font", font) :: (if font = "" then [ ("initial", "yes") ] else []))
    @ if restart then [ ("restart", "yes") ] else [])

let previous_font ctx _ =
  let st = fmt ctx in
  (match st.fonts with _ :: rest -> st.fonts <- rest | [] -> ());
  emit ctx "pf" ~brk:false
    (match st.fonts with
    | f :: _ when f <> "" -> [ ("font", f) ]
    | _ -> [ ("initial", "yes") ])

let first_word = Scan.first_word

let define_font ctx ops =
  match first_word ops with
  | "", _ -> Ctx.error ctx ".df: font name expected"
  | n, rest -> emit ctx "df" ~brk:false [ ("name", n); ("spec", rest) ]

let hyphenate ctx ops =
  let st = fmt ctx in
  let ws = List.map lc (tokens ops) in
  let modes, opts = List.partition (fun w -> w = "on" || w = "off") ws in
  let mode = match modes with m :: _ -> Some m | [] -> None in
  Option.iter (fun m -> st.hyph <- m = "on") mode;
  emit ctx "hy" ~brk:false
    ((match mode with Some m -> [ ("mode", m) ] | None -> [])
    @ if opts = [] then [] else [ ("options", String.concat " " opts) ])

(* ---- .tr and .dv --------------------------------------------------------------- *)

(* A character operand: one character (in UTF-8) or two hexadecimal
   digits, an EBCDIC code ([Ebcdic]); its Unicode code point. *)
let char_operand s =
  if s = "" then None
  else
    let d = String.get_utf_8_uchar s 0 in
    if Uchar.utf_decode_length d = String.length s then
      Some (Uchar.to_int (Uchar.utf_decode_uchar d))
    else Option.map Ebcdic.to_unicode (Ebcdic.of_hex s)

let utf8 c =
  let b = Buffer.create 2 in
  Buffer.add_utf_8_uchar b (Uchar.of_int c);
  Buffer.contents b

(* .tr [s t ...] (LR p.404): pairs of a source and its output
   character; no operands restores the initial table.  A source without
   its output character is an error (the pairs before it are taken). *)
let translate ctx ops =
  let tbl = Doc.tr_table (doc ctx) in
  let rec go = function
    | [] -> ()
    | [ a ] when char_operand a = None ->
        Ctx.error ctx ".tr: invalid character %s" a
    | [ a ] -> Ctx.error ctx ".tr: no output character for %s" a
    | a :: b :: rest -> (
        match (char_operand a, char_operand b) with
        | Some src, Some dst ->
            if dst = src then Hashtbl.remove tbl src
            else Hashtbl.replace tbl src (utf8 dst);
            go rest
        | _ -> Ctx.error ctx ".tr: invalid character %s %s" a b)
  in
  match Scan.words ops with [] -> Hashtbl.reset tbl | ws -> go ws

(* .dv name [FONT f] [BASELINE b] [/string[/]] | .dv name [TEXT] [/string[/]]
   (SH35-0069 p.258-261; SX26-3723 .DV): a text variable, "known text" with
   an optional font and baseline shift (positive is up, as for .sb, p.107).
   With FONT, BASELINE or TEXT the symbol's value is the string between
   two marks ([Doc.define_variable]) and it becomes the hint gml:dv where
   it enters the text: text= the string (substituted like any value),
   font=, baseline= (vertical space units, normalised), name=, break="no";
   a plain [.dv name /string] is a symbol with that value (IBM's DSMPROF3
   defines its list labels so, under .su off, and one as a control word
   line, ".dv @id@l@o9 /.dsm#supr &@item#.").  The string is the rest of
   the line after its delimiter (the first character after the keywords),
   without a closing delimiter.  The name is at most 10 characters and
   not an array (LR p.157); FONT and BASELINE each exclude TEXT, the
   last one given counting (p.159 r12); BASELINE without FONT is allowed
   (the syntax, p.157).  DCF-VERIFY (not in LR Rel 4): with no string
   the variable is the null string. *)
let define_variable ctx ops =
  let name, rest = first_word ops in
  if name = "" then Ctx.error ctx ".dv: symbol name expected"
  else if String.contains name '(' then
    Ctx.error ctx ".dv %s: an array symbol is not allowed" name
  else if String.length name > 10 then
    Ctx.error ctx ".dv %s: a name of at most 10 characters expected" name
  else
    let rec keys acc rest =
      let w, r = first_word rest in
      match lc w with
      | "text" ->
          keys
            (("", "text")
            :: List.remove_assoc "font" (List.remove_assoc "baseline" acc))
            r
      | ("font" | "baseline") as k ->
          let v, r = first_word r in
          if v = "" then Error (Printf.sprintf "%s: value expected" k)
          else
            let v = if k = "baseline" then norm Units.Vertical v else v in
            keys ((k, v) :: List.remove_assoc k (List.remove_assoc "" acc)) r
      | _ -> Ok (List.rev acc, rest)
    in
    match keys [] rest with
    | Error e -> Ctx.error ctx ".dv %s: %s" name e
    | Ok (_, rest) when rest <> "" && Chars.is_tag_char rest.[0] ->
        Ctx.error ctx ".dv %s: FONT, BASELINE, TEXT or /string expected, not %s"
          name
          (fst (first_word rest))
    | Ok (k, rest) ->
        let v = if rest = "" then "" else snd (Scan.strip_delimited rest) in
        let text_form = List.mem_assoc "" k in
        let k = List.remove_assoc "" k in
        Control.check_name ctx ".dv" name (fun () ->
            let value =
              if k = [] && not text_form then v
              else Doc.define_variable (doc ctx) (("name", name) :: k) v
            in
            match Ctx.Sym.set ctx name value with
            | Ok () -> ()
            | Error e -> Ctx.error ctx ".dv: %s" e)

(* ---- implicit words ------------------------------------------------------------ *)

let break_ ctx _ = emit ctx "br" ~brk:true []
let blank_line ctx _ = emit ctx "sp" ~brk:true [ ("n", "1"); ("unit", "line") ]
let null_line ctx _ = Doc.cancel_continuation (doc ctx)

let device word ctx _ =
  Ctx.warn_once ctx ("device-" ^ word) "ignored device control word .%s" word

(* ---- the table ------------------------------------------------------------------- *)

type brk = Node.brk = Yes | No | Varies | Not_a_hint

(* [puts]: the nodes a word puts out, each with its break when it is not
   the word's ([None]); a gml:lines scope is [Doc.lines_node]. *)
type row = {
  name : string;
  brk : brk;
  grammar : string;
  puts : (Node.t * brk option) list;
  run : Ctx.t -> string -> unit;
}

let row name brk grammar puts run = { name; brk; grammar; puts; run }

(* a node with the word's break; with break="no" whatever the word does *)
let p n = (n, None)
let quiet n = (n, Some No)
let lines = p Doc.lines_node

let table =
  [
    row "br" Yes "" [ p N.br ] break_;
    row "lb" Yes "(leading blank)" [ p N.br ] break_;
    row "lt" Yes "(leading tab)" [ p N.br ] break_;
    row "bl" Yes "(blank line)" [ p N.sp ] blank_line;
    row "nl" Not_a_hint "(null line)" [] null_line;
    row "sp" Yes "[v] [a]" [ p N.sp ] (space "sp");
    row "sk" Yes "[v] [a|c]" [ p N.sk ] (space "sk");
    row "ce" Yes "[n|on|off|text]" [ lines ] (counted ~brk:true "ce");
    row "ri" Yes "[n|on|off|text]" [ lines ] (counted ~brk:true "ri");
    row "us" No "[n|on|off|text]" [ lines ] (counted ~brk:false "us");
    row "up" No "[n|on|off|text]" [ lines ] (counted ~brk:false "up");
    row "uc" No "[n|on|off|text]" [ lines ] (counted ~brk:false "uc");
    row "in" Varies "[h] [[for] v1] [[after] v2] [nobreak]"
      [ p N.in_ ]
      (indent left_side);
    row "ir" Varies "[h] [[for] v1] [[after] v2] [nobreak]"
      [ p N.ir ]
      (indent right_side);
    row "il" Yes "h" [ p N.il ] (one_line "il" 1);
    row "un" Yes "h" [ p N.un ] (one_line "un" (-1));
    row "of" Yes "[h]" [ p N.of_ ] offset;
    row "ll" Yes "[h]" [ p N.ll ] line_length;
    row "fo" Yes "[on|off|left|right|center|inside|outside] [extend|fold|trunc]"
      [ p N.fo ]
      (format false);
    row "nf" Yes "[on|off|left|right|center|inside|outside] [extend|fold|trunc]"
      [ p N.nf ]
      (format true);
    row "ju" Yes "[on|off]" [ p N.ju ] justify;
    row "pa" Yes "[n|+n|-n|nostart] | odd|even [on|off]" [ p N.pa ] page;
    row "cp" Yes "[v]" [ p N.cp ] (conditional_eject "cp");
    row "cc" Yes "[v]" [ p N.cc ] (conditional_eject "cc");
    row "cb" Yes "" [ p N.cb ] (generic "cb" ~brk:true);
    row "bx" Yes "[off|can|new|set|add|char] positions" [ p N.bx ] box;
    row "hr" Yes "[rule] h1|left [[to] h2|for l|right] ..." [ p N.hr ] hrule;
    row "vr" Yes "rule spec" [ p N.vr ] (generic "vr" ~brk:true);
    row "kp" Varies "on|off|float|delay|inline|v[+v]" [ p N.kp ] keep;
    (* .fn off: the revision code hints of the restored environment *)
    row "fn" No "on|off|leader" [ p N.fn; p N.rc ] Env.footnote;
    row "rh" Yes "[odd|even] on|off|cancel|sup|res|execute"
      [ p N.rh_element; p N.rh ]
      (Env.running "rh");
    row "rf" Yes "[odd|even] on|off|cancel|sup|res|execute"
      [ p N.rf_element; p N.rf ]
      (Env.running "rf");
    row "h0" Yes "text" [ p N.h; quiet N.tcmark ] (Sect.heading 0);
    row "h1" Yes "text" [ p N.h; quiet N.tcmark ] (Sect.heading 1);
    row "h2" Yes "text" [ p N.h; quiet N.tcmark ] (Sect.heading 2);
    row "h3" Yes "text" [ p N.h; quiet N.tcmark ] (Sect.heading 3);
    row "h4" Yes "text" [ p N.h; quiet N.tcmark ] (Sect.heading 4);
    row "h5" Yes "text" [ p N.h; quiet N.tcmark ] (Sect.heading 5);
    row "h6" Yes "text" [ p N.h; quiet N.tcmark ] (Sect.heading 6);
    row "dh" No "n options" [ p N.dh ] Sect.define_head;
    row "tc" Yes "[n] [title|/]" [ p N.tc; p N.h; p N.sk; p N.tcentry ] Sect.toc;
    row "pt" No "text | .xx line" [ p N.tcmark ] Sect.put_toc;
    row "sx" Yes "[f] [c] /left/fill/right/" [ p N.sx ] Sect.split_text;
    row "tp" Yes "[add|delete|set] stops" [ p N.tp ] (tabs "tp");
    row "tb" Yes "[add|clr|del|set] stops" [ p N.tb ] (tabs "tb");
    row "bf" No "[font...] [=]" [ p N.bf ] begin_font;
    row "pf" No "" [ p N.pf ] previous_font;
    row "df" No "name spec" [ p N.df ] define_font;
    row "hy" No "[on|off] [options]" [ p N.hy ] hyphenate;
    row "hw" No "word"
      [ p N.hw ]
      (fun ctx ops ->
        emit ctx "hw" ~brk:false [ ("word", Scan.trim_spaces ops) ]);
    row "rc" No
      "n c [font f] | n on|off|on/off | * c | adjust [h] [left|right] | align \
       [left|right|inside|outside|outcol]"
      [ p N.rc; lines ]
      Env.revision;
    row "bc" No "on|off" [ p N.bc ] (generic ~read:plain "bc" ~brk:false);
    row "fl" No "on|off|dump ..."
      [ p N.fl ]
      (generic ~read:plain "fl" ~brk:false);
    row "ls" Varies
      "normal v | by f | skip|space|text|all f [f] | ... [nobreak]"
      [ p N.ls ]
      line_spacing_word;
    row "sb" No "[v]" [ p N.sb ] (generic ~read:vertical "sb" ~brk:false);
    row "ws" No "normal h | by f"
      [ p N.ws ]
      (generic ~read:word_spacing "ws" ~brk:false);
    row "es" No "normal h | by f"
      [ p N.es ]
      (generic ~read:word_spacing "es" ~brk:false);
    row "wz" Yes "on|off" [ p N.wz ] (generic ~read:plain "wz" ~brk:true);
    row "is" No "[to] h [blank|break|absolute]"
      [ p N.is ]
      (generic "is" ~brk:false);
    row "ic" No "..." [ p N.ic ] (generic "ic" ~brk:false);
    row "ud" No "on|off|rule v"
      [ p N.ud ]
      (generic ~read:vertical "ud" ~brk:false);
    row "dr" No "name spec" [ p N.dr ] (generic "dr" ~brk:false);
    row "pn" No "on|off|offno|roman|arabic|alpha|... | n | pref x"
      [ p N.pn ]
      (generic ~read:plain "pn" ~brk:false);
    row "pl" No "[v]" [ p N.pl ] (generic ~read:vertical "pl" ~brk:false);
    row "pw" No "[h]" [ p N.pw ] (generic "pw" ~brk:false);
    row "pm" Yes "[nobind] h [h]" [ p N.pm ] (generic "pm" ~brk:true);
    row "tm" No "[v]" [ p N.tm ] (generic ~read:vertical "tm" ~brk:false);
    row "bm" No "[v]" [ p N.bm ] (generic ~read:vertical "bm" ~brk:false);
    row "cl" Yes "[h]" [ p N.cl ] (generic "cl" ~brk:true);
    row "cd" Yes "n positions" [ p N.cd ] (generic ~read:columns "cd" ~brk:true);
    row "sc" Yes "" [ p N.sc ] (generic "sc" ~brk:true);
    row "mc" Yes "" [ p N.mc ] (generic "mc" ~brk:true);
    row "tr" Not_a_hint "pairs of c|hh" [] translate;
    (* the hint gml:dv is put out where the symbol is used ([Doc]) *)
    row "dv" Not_a_hint "name [font f] [baseline b] [text] /string"
      [ quiet Doc.dv_node ]
      define_variable;
    row "sa" No "[envname]" [ p N.sa ] Env.save_env;
    (* .re: the hints that establish the restored state again, and the
       line scopes in force when it was saved ([Env.restore]) *)
    row "re" Varies "[envname]"
      (p N.re
      :: List.map quiet
           [
             N.in_;
             N.of_;
             N.ir;
             N.ll;
             N.fo;
             N.hy;
             N.pf;
             N.bf;
             N.rc;
             Doc.lines_node;
           ])
      Env.restore_env;
    row "fv" No "top|bottom|center|justify"
      [ p N.fv ]
      (generic ~read:plain "fv" ~brk:false);
    row "pi" No "[start|end|order|ref] [key /k1/k2/k3/] /t1[/t2[/t3[/page]]]"
      [ p N.pi ]
      Sect.put_index;
    row "ix" Yes "[n] [name|control|/]" [ p N.ix ] Sect.index;
  ]
  @ List.map
      (fun w -> row w Not_a_hint "(ignored)" [] (device w))
      [ "dd"; "it"; "sv"; "dl"; "uw"; "oc"; "sy"; "te"; "lo" ]

let names = List.map (fun r -> r.name) table
let install ctx = List.iter (fun r -> Ctx.register ctx r.name r.run) table

(** The native implicit words, for [Interp]. *)
let implicit ctx w line = (List.find (fun r -> r.name = w) table).run ctx line
