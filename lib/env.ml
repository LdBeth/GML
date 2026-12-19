(* Saved environments (.sa/.re), revision codes (.rc), footnotes (.fn)
   and running headings and footings (.rh/.rf). *)

open Ctx
module N = Node.N

let doc ctx = ctx.Ctx.doc
let fmt ctx = ctx.Ctx.fmt
let lc = String.lowercase_ascii
let emit = Ctx.emit_hint

(* ---- footnotes, running headings ----------------------------------------------- *)

let close_flow ctx name =
  match Doc.end_element ~force:true (doc ctx) name with
  | Doc.Closed forced ->
      List.iter
        (fun n ->
          Ctx.warn ctx "element %s implicitly closed by .%s off" n
            (String.sub name 4 2))
        forced
  | Doc.Not_open ->
      Ctx.warn ctx ".%s off: no definition in progress" (String.sub name 4 2)
  | Doc.Mismatch _ -> ()

(* ---- revision code state (used by .re and .rc) ---------------------------------- *)

let rc_attrs (rc : Ctx.rc) n =
  let d =
    Option.value (List.assoc_opt n rc.defs)
      ~default:{ rchar = " "; rfont = None }
  in
  [ ("code", string_of_int n); ("char", d.rchar) ]
  @ match d.rfont with Some f -> [ ("font", f) ] | None -> []

(* The hints that take a backend from revision state [a] to [b]. *)
let rc_changes ctx (a : Ctx.rc) (b : Ctx.rc) =
  let active (r : Ctx.rc) =
    match r.stack with n :: _ -> Some (rc_attrs r n) | [] -> None
  in
  (match (active a, active b) with
  | x, y when x = y -> ()
  | _, Some attrs -> emit ctx "rc" ~brk:false (("state", "on") :: attrs)
  | _, None -> emit ctx "rc" ~brk:false [ ("state", "off") ]);
  let l = a.adjust_left <> b.adjust_left
  and r = a.adjust_right <> b.adjust_right in
  if l && r && b.adjust_left = b.adjust_right then
    emit ctx "rc" ~brk:false [ ("adjust", b.adjust_left) ]
  else begin
    if l then
      emit ctx "rc" ~brk:false [ ("adjust", b.adjust_left); ("side", "left") ];
    if r then
      emit ctx "rc" ~brk:false [ ("adjust", b.adjust_right); ("side", "right") ]
  end;
  if a.rc_align <> b.rc_align then
    emit ctx "rc" ~brk:false [ ("align", b.rc_align) ]

(* ---- saved environments ------------------------------------------------------ *)

(* .sa/.re save and restore "the active and page environments along
   with the .TI and .TR translate tables" (LR p.451, Table 25).  Of
   them the engine tracks: the indention (with a temporary one until
   changed), offset and right indention, the formatting mode (.fo/.nf),
   the current font and font save stack, hyphenation, the line length
   and the revision codes (definitions, the codes on, ADJUST, ALIGN;
   LR p.303 r7) ([Ctx.fmt]); the .tr table; the .dc characters of the
   active environment, CONT CW GML MCS PS (LR p.451; [Ctx.chars]); and
   the .ce .ri .us .up .uc line counts (the lines remaining, or ON;
   Table 25 note 2).  The rest of the indention (Table 25 note 3: .IN
   .IL .UN .OF "individually saved"), the FOR/AFTER distances left and
   a pending .il/.un, is the backend's: gml.tex saves it at gml:sa and
   puts it back at gml:re.  Not tracked: .ti (not implemented), tabs,
   line spacing, baseline and the page layout words, which are hints
   only.  A footnote saves the active environment when
   it starts and restores it when it ends (LR p.451). *)

let fn_env = " fn" (* a name no .sa operand can give *)
let line_words = [ "ce"; "ri"; "us"; "up"; "uc" ]

let line_state d =
  List.fold_right
    (fun (sc : Doc.scope) acc ->
      if List.mem sc.word line_words && not (List.mem_assoc sc.word acc) then
        (sc.word, sc.remaining) :: acc
      else acc)
    (Doc.active_scopes d) []

let copy_chars (c : Chars.t) = { c with Chars.cw_ind = c.Chars.cw_ind }

let snapshot ?(initial = false) ctx env =
  if initial then
    {
      env;
      sfmt = initial_fmt ();
      str = Hashtbl.create 1;
      schars = Chars.create ();
      slines = [];
    }
  else
    {
      env;
      sfmt = copy_fmt (fmt ctx);
      str = Hashtbl.copy (Doc.tr_table (doc ctx));
      schars = copy_chars ctx.chars;
      slines = line_state (doc ctx);
    }

(* .sa name replaces an environment saved with that name; the unnamed
   ones are a stack (LR p.323) *)
let save ctx env =
  let sv = snapshot ctx env in
  if env = "" || env = fn_env then ctx.saved <- sv :: ctx.saved
  else begin
    ctx.saved <- sv :: List.filter (fun s -> s.env <> env) ctx.saved
  end

(* Does restoring [sv] change the formatting mode (.fo/.nf) or the
   centring (.ce/.ri)?  Then .re breaks (LR p.309 r3, r4).  The column
   definition, which also makes it break, is not tracked. *)
let re_breaks ctx sv =
  let st = fmt ctx and old = sv.sfmt in
  st.fill <> old.fill || st.align <> old.align
  || st.overdraw <> old.overdraw
  ||
  let cur = line_state (doc ctx) in
  List.exists
    (fun w -> List.assoc_opt w cur <> List.assoc_opt w sv.slines)
    [ "ce"; "ri" ]

(* Restore [sv]; with [hints], emit for each part that changes the hint
   that establishes it again (restore="yes", break="no": the break, if
   any, is the gml:re's), so a backend that does not know gml:re still
   follows: .in/.of, .ir, .ll, the format mode, .hy and the fonts (.pf
   while the saved font stack is a tail of the current one, else .bf of
   the saved font); and the line scopes .ce .ri .us .up .uc in force
   when it was saved begin again with the lines they had left.  The
   revision codes ([rc_changes]: the active code, ADJUST, ALIGN) are put
   out also without [hints], at the end of a footnote. *)
let restore ?(hints = true) ctx sv =
  let st = fmt ctx and old = sv.sfmt in
  let tbl = Doc.tr_table (doc ctx) in
  Hashtbl.reset tbl;
  Hashtbl.iter (Hashtbl.replace tbl) sv.str;
  (let c = ctx.chars and s = sv.schars in
   c.Chars.cont <- s.Chars.cont;
   c.Chars.cw_sep <- s.Chars.cw_sep;
   c.Chars.gml_delim <- s.Chars.gml_delim;
   c.Chars.gml_end <- s.Chars.gml_end;
   c.Chars.mcs <- s.Chars.mcs;
   c.Chars.ps <- s.Chars.ps);
  let re name changed attrs =
    if hints && changed then
      emit ctx name ~brk:false (attrs @ [ ("restore", "yes") ])
  in
  let cur = copy_fmt st in
  st.left <- old.left;
  st.left_tmp <- old.left_tmp;
  st.right <- old.right;
  st.right_tmp <- old.right_tmp;
  st.offset <- old.offset;
  st.ll <- old.ll;
  st.fill <- old.fill;
  st.align <- old.align;
  st.overdraw <- old.overdraw;
  st.fonts <- old.fonts;
  st.hyph <- old.hyph;
  st.rc <- old.rc;
  let lm (f : Ctx.fmt) = Ctx.margin f.left f.left_tmp
  and rm (f : Ctx.fmt) = Ctx.margin f.right f.right_tmp in
  re "in" (lm cur <> lm old) (Units.attrs ~default:"ch" "left" (lm old));
  re "of" (cur.offset <> old.offset)
    (Units.attrs ~default:"ch" "offset" old.offset);
  re "ir" (rm cur <> rm old) (Units.attrs ~default:"ch" "right" (rm old));
  re "ll" (cur.ll <> old.ll)
    (match old.ll with
    | None -> [ ("length", "default") ]
    | Some l -> Units.attrs ~default:"ch" "length" l);
  re "fo"
    (cur.fill <> old.fill || cur.align <> old.align
    || cur.overdraw <> old.overdraw)
    (Ctx.mode_attrs old);
  re "hy" (cur.hyph <> old.hyph) [ ("mode", if old.hyph then "on" else "off") ];
  if cur.fonts <> old.fonts then begin
    let n = List.length cur.fonts - List.length old.fonts in
    let rec drop k l = if k = 0 then l else drop (k - 1) (List.tl l) in
    if n > 0 && drop n cur.fonts = old.fonts then
      for i = 1 to n do
        re "pf" true
          (match drop i cur.fonts with
          | f :: _ when f <> "" -> [ ("font", f) ]
          | _ -> [ ("initial", "yes") ])
      done
    else
      re "bf" true
        (match old.fonts with
        | f :: _ when f <> "" -> [ ("font", f) ]
        | _ -> [ ("font", ""); ("initial", "yes") ])
  end;
  (* the revision codes also after a footnote: the marking of the text
     that follows it changes *)
  rc_changes ctx cur.rc old.rc;
  if hints then begin
    let d = doc ctx in
    let cur = line_state d in
    List.iter
      (fun w ->
        let now = List.assoc_opt w cur and was = List.assoc_opt w sv.slines in
        if now <> was then begin
          if now <> None then ignore (Doc.close_scope d w);
          match was with
          | Some r ->
              let n = match r with Some n -> string_of_int n | None -> "on" in
              Doc.open_scope d (Doc.make_scope ~word:w ~n ~brk:false [] r)
          | None -> ()
        end)
      line_words
  end

(* .sa [envname] (LR p.323) *)
let save_env ctx ops =
  let env = String.uppercase_ascii (Scan.trim_spaces ops) in
  save ctx env;
  emit ctx "sa" ~brk:false (if env = "" then [] else [ ("name", env) ])

(* .re [envname] (LR p.309): without a name the most recently saved
   unnamed environment, taken off the stack; with one the environment
   saved with that name, which stays (the others are not dropped).  With
   no unnamed environment saved, .re restores the initial values (r2).
   A footnote's environment is not restored by .re.  The gml:re breaks
   when the formatting mode or centring changes ([re_breaks]). *)
let restore_env ctx ops =
  let env = String.uppercase_ascii (Scan.trim_spaces ops) in
  let found =
    if env = "" then List.find_opt (fun sv -> sv.env = "") ctx.saved
    else List.find_opt (fun sv -> sv.env = env) ctx.saved
  in
  let apply sv =
    emit ctx "re" ~brk:(re_breaks ctx sv)
      (if env = "" then [] else [ ("name", env) ]);
    restore ctx sv
  in
  match found with
  | None when env = "" -> apply (snapshot ~initial:true ctx "")
  | None -> Ctx.warn ctx ".re %s: no environment saved with this name" env
  | Some sv ->
      if env = "" then ctx.saved <- List.filter (fun s -> s != sv) ctx.saved;
      apply sv

(* .fn on saves the environment and clears the offset (SH20-9161-3
   p.110); .fn off restores it, without hints: the footnote is a flow of
   its own in the tree. *)
let footnote ctx ops =
  let start attrs =
    save ctx fn_env;
    (fmt ctx).offset <- Units.zero;
    Doc.start_element (doc ctx) (Node.qname N.fn) attrs
  in
  match List.map lc (Units.tokens ops) with
  | [] | [ "on" ] -> start []
  | [ "leader" ] -> start [ ("kind", "leader") ]
  | [ "off" ] ->
      close_flow ctx (Node.qname N.fn);
      Option.iter
        (fun sv ->
          ctx.saved <- List.filter (fun s -> s != sv) ctx.saved;
          restore ~hints:false ctx sv)
        (List.find_opt (fun sv -> sv.env = fn_env) ctx.saved)
  | _ -> Ctx.error ctx ".fn: ON, OFF or LEADER expected"

(* .rh/.rf [ODD|EVEN] [ON|OFF|CANCEL|SUP|RES|EXECUTE] (LR p.310-314):
   a break (p.310, p.314); ODD or EVEN limits the definition, or the
   CANCEL, SUP and RES action, to those pages (page=); the element
   gml:rh/gml:rf carries break="yes" as gml:h does. *)
let running word ctx ops =
  let name = "gml:" ^ word in
  let page p = match p with Some p -> [ ("page", p) ] | None -> [] in
  let parity, rest =
    match List.map lc (Units.tokens ops) with
    | (("odd" | "even") as p) :: rest -> (Some p, rest)
    | l -> (None, l)
  in
  (* .rh or .rf inside a definition ends it (LR p.311 r4, p.315 r4):
     DSMPROF3's duplex footings are .rf odd ... .rf even ... .rf off *)
  let end_open () =
    List.iter
      (fun n -> if Doc.is_open (doc ctx) n then close_flow ctx n)
      [ "gml:rh"; "gml:rf" ]
  in
  match (parity, rest) with
  | None, [ "off" ] -> close_flow ctx name
  | _, [ (("cancel" | "sup" | "res" | "execute") as a) ] ->
      end_open ();
      emit ctx word ~brk:true (("action", a) :: page parity)
  | _, ([] | [ "on" ]) ->
      end_open ();
      Doc.start_running (doc ctx);
      Doc.start_element (doc ctx) name (page parity @ [ ("break", "yes") ])
  | _ ->
      Ctx.error ctx
        ".%s: [ODD|EVEN] ON, OFF, CANCEL, SUP, RES or EXECUTE expected" word

(* ---- revision codes ------------------------------------------------------------ *)

(* .rc (LR p.301-306): the engine keeps the whole state ([Ctx.rc], in
   [Ctx.fmt]: part of the active environment, r7) and puts out what it
   resolves to, never a definition:
   - the active code: [state="on" code char [font]] each time it
     changes (an ON, the OFF of the active code bringing back the code
     stacked under it, r5), [state="off"] when none is left;
   - [adjust="h" [side="left|right"]] and [align="..."];
   - [.rc * c] and [.rc n ON/OFF]: the next line, a gml:lines scope
     ([char], and [code] [font] for a code). *)
let revision ctx ops =
  let st = fmt ctx in
  let rc = st.rc in
  let set rc' =
    st.rc <- rc';
    rc_changes ctx rc rc'
  in
  let line attrs =
    Doc.open_scope (doc ctx)
      (Doc.make_scope ~word:"rc" ~n:"1" ~brk:false attrs (Some 1))
  in
  let single c =
    Uchar.utf_decode_length (String.get_utf_8_uchar c 0) = String.length c
  in
  let on n = List.mem n rc.stack in
  let defined n what =
    if not (List.mem_assoc n rc.defs) then
      Ctx.warn ctx
        ".rc %d %s: revision code %d is not defined; its character is a blank" n
        what n
  in
  let define n c font =
    if not (single c) then
      Ctx.error ctx ".rc %d: one revision character expected, not %s" n c
    else if on n then
      Ctx.warn ctx
        ".rc %d: invalid .RC definition: revision code %d is on (ignored)" n n
    else
      st.rc <-
        {
          rc with
          defs = (n, { rchar = c; rfont = font }) :: List.remove_assoc n rc.defs;
        }
  in
  let code n rest =
    match (List.map lc rest, rest) with
    | [], _ -> define n " " None
    | [ "on" ], _ -> (
        match rc.stack with
        | m :: _ when m = n ->
            Ctx.warn ctx ".rc %d on: .RC mode was on already (ignored)" n
        | s when List.length s >= 9 ->
            Ctx.warn ctx ".rc %d on: .RC stack overflow (ignored)" n
        | s ->
            defined n "on";
            set { rc with stack = n :: s })
    | [ "off" ], _ -> (
        match rc.stack with
        | m :: s when m = n -> set { rc with stack = s }
        | s when List.mem n s ->
            let rec drop = function
              | m :: s when m = n -> s
              | m :: s -> m :: drop s
              | [] -> []
            in
            st.rc <- { rc with stack = drop s }
        | _ -> Ctx.warn ctx ".rc %d off: .RC mode was off already (ignored)" n)
    | [ "on/off" ], _ ->
        defined n "on/off";
        line (rc_attrs rc n)
    | [ _ ], [ c ] -> define n c None
    | [ _; "font"; _ ], [ c; _; f ] -> define n c (Some f)
    | [ _; "font" ], _ -> Ctx.error ctx ".rc %d: FONT needs a font name" n
    | _ ->
        Ctx.error ctx ".rc %d: unexpected operands %s" n
          (String.concat " " (List.tl rest))
  in
  (* not [Units.tokens]: "+" or "-" is a revision character *)
  match Scan.words ops with
  | [] -> Ctx.error ctx ".rc: operands expected"
  | [ "*" ] -> line [ ("char", " ") ]
  | [ "*"; c ] when single c -> line [ ("char", c) ]
  | "*" :: c :: _ ->
      Ctx.error ctx ".rc *: one revision character expected, not %s" c
  | w :: rest when lc w = "adjust" -> (
      let side w = List.mem (lc w) [ "left"; "right" ] in
      let width h =
        match Units.parse Units.Horizontal h with
        | Ok { sign = None; value } -> Ok (Units.token value)
        | Ok _ -> Error ("invalid revision code field width " ^ h)
        | Error e -> Error e
      in
      let h, side =
        match rest with
        | [] -> (Ok rc_adjust_default, None)
        | [ s ] when side s -> (Ok rc_adjust_default, Some (lc s))
        | [ h ] -> (width h, None)
        | [ h; s ] when side s && not (side h) -> (width h, Some (lc s))
        | _ :: extra ->
            (Error ("unexpected operands " ^ String.concat " " extra), None)
      in
      let adjust h side =
        emit ctx "rc" ~brk:false
          (("adjust", h)
          :: (match side with Some s -> [ ("side", s) ] | None -> []))
      in
      match (h, side) with
      | Error e, _ -> Ctx.error ctx ".rc adjust: %s" e
      | Ok h, Some "left" ->
          st.rc <- { rc with adjust_left = h };
          adjust h side
      | Ok h, Some _ ->
          st.rc <- { rc with adjust_right = h };
          adjust h side
      | Ok h, None ->
          st.rc <- { rc with adjust_left = h; adjust_right = h };
          adjust h side)
  | w :: rest when lc w = "align" -> (
      let align a =
        st.rc <- { rc with rc_align = a };
        emit ctx "rc" ~brk:false [ ("align", a) ]
      in
      match List.map lc rest with
      | [] -> align "left"
      | [ (("left" | "right" | "inside" | "outside" | "outcol") as a) ] ->
          align a
      | _ ->
          Ctx.error ctx
            ".rc align: LEFT, RIGHT, INSIDE, OUTSIDE or OUTCOL expected, not %s"
            (String.concat " " rest))
  | n :: rest -> (
      match int_of_string_opt n with
      | Some k
        when k >= 1 && k <= 9
             && String.for_all (fun c -> c >= '0' && c <= '9') n ->
          code k rest
      | Some _ when String.for_all (fun c -> c >= '0' && c <= '9') n ->
          Ctx.error ctx ".rc: revision code 1 to 9 expected, not %s" n
      | _ ->
          Ctx.error ctx
            ".rc: a revision code 1 to 9, *, ADJUST or ALIGN expected, not %s" n
      )
