(* The main loop: the per-line processing of SCRIPT/VS.

   Per-line order.  A physical input line (a line of a file or macro,
   [Ctx.Raw]) goes through these steps; the numbers are referred to
   below.

   1. Macro definition capture.  While a [.dm name on] definition is in
      progress, the raw line is appended to the body: no substitution, no
      tag scanning, nothing executed (LR p.143).  The definition ends at
      a [.dm off] line, which must start in column 1 without the
      modifier (p.143).  An inline [.dm x on] line also ends it
      (SH35-0069 p.280: "an inline form of .DM within an inline form
      will cause the initial macro definition to end"), and then starts
      its own definition.  Single-line and subscripted [.dm] lines are
      just body lines.
   2. Ignored conditional sections ([.cs n ignore]).  Their lines are
      not skipped here: their macros and GML tags are still resolved
      (SH35-0069 p.268; Starter Set :psc/:epsc, SSR B.2.16), in step 6,
      where native control words other than [.cs] and the text are
      dropped ([Control.cs_ignoring]).  Residual text is dropped.
   3. Comments and labels, on the raw line: a [.*] line is ignored as a
      whole, separators included, and never substituted (p.44); a label
      line [...name] is not substituted either.  The text after the
      label, from its first non-blank character, is a new input line
      (LR p.60).
   4. Symbol substitution of the whole line, if [.su] is on (p.229-230,
      chapter 21), right to left, with the extended symbol rule: a value
      that begins with the separator splits the line there, the rest
      becoming new input lines (p.257-258).  Substitution comes before
      the line is classified, so a control word can come out of a symbol
      and a separator out of a value is a separator (p.258).  With
      [.su off], [.se] and [.if] lines still have their operands
      substituted, by those words themselves ([Ctx.line_substituted]).
   5. Classification of the substituted line, and the separator rule
      (p.40-41, [Line.split]): a control word line is split at every
      separator unless it has the [.'] modifier, which acts on this one
      line only (p.258); a text line is split only at a separator
      followed by the indicator and a control word name, the part before
      it being text with continuation (no word space).  The rest is the
      next input line.
   6. Dispatch.  A control word line: with [.ms on] and no modifier, the
      longest name ([Line.control.long]) is tried as a macro first,
      then (with [.ly on|mac], when it is not a control word name) as a
      member of the macro library, which defines it ([Library], p.282);
      otherwise the first two characters are the control word (p.40,
      p.271); the long forms .AND .ELSE .THEN .GOTO are their
      two-character words ([Control.word_of]).  A text line: the
      continuation character ([.dc cont], p.47) is removed from its end;
      a null line, a blank line, a leading blank and a leading tab are
      the implicit control words [.nl], [.bl], [.lb] and [.lt] (p.281):
      a macro of that name (with [.ms on]) is invoked with the line as
      [&*]; for [.lb]/[.lt] the line is processed as text after the
      macro (the macro replaces the break, p.281: [.dm lb /.*] makes the
      blank an ordinary one).  Natively [.lb]/[.lt] give a break hint
      (none in no-fill mode) and then the line; in fill mode [.bl] is
      [.sp 1] and [.nl] only cancels a continuation, in no-fill mode
      both are text lines ([Hints.implicit]).  Text then goes to
      [Gmlproc.text], which scans it for GML tags once [.gs tag on].
   Literal mode ([.li], LR p.230-231).  While [.li on] or [.li n] is in
      effect, steps 3-6 are replaced: only a [.li off] line is a control
      word; every other line is substituted (if [.su] is on) and is
      text, scanned for GML tags, with no separator split and no
      implicit words.

   The rest of a split line ([Ctx.Split]) and the target of [.if],
   [.th], [.el] start at step 3 but skip step 4: they are never
   substituted again.  They are not physical lines, so step 1 (the end of
   a definition) and the implicit words of step 6 do not apply to them.
   [.ur] lines ([Ctx.Force_subst]) are substituted whatever [.su] says.

   The text after a GML tag (residual text and the rest of the line)
   comes back as [Ctx.Residual] lines: substituted with the whole line
   before the tag's APF ran, never a control word, only scanned for tags
   (SH35-0069 p.294).  While capturing a [.dm] body they are captured. *)

let is_cw ctx = Ctx.is_cw_name ctx

(* ---- step 1: capture ----------------------------------------------------- *)

let dm_operands ctx s =
  match Line.classify ctx.Ctx.chars s with
  | Line.Control c when c.name = "dm" -> Some (Line.operands c)
  | _ -> None

(* [.dm off], in column 1 and without the modifier (LR p.143). *)
let ends_definition ctx s =
  match Line.classify ctx.Ctx.chars s with
  | Line.Control c ->
      c.name = "dm" && (not c.quoted)
      && String.lowercase_ascii (Scan.trim_spaces (Line.operands c)) = "off"
  | _ -> false

let starts_definition ctx s =
  match Option.map Macro.parse_dm (dm_operands ctx s) with
  | Some (Macro.Begin _) -> true
  | _ -> false

(* ---- step 6: dispatch -------------------------------------------------------- *)

(* An unresolved macro from the library ([.ly on|mac], p.282): with
   [.ms on] and without the modifier, like any macro call, when the long
   name is not itself a control word name (so [.sp] never searches the
   library).  The library is searched before the two-character native
   word: [.dsmgdoc] is the macro DSMGDOC, not [.ds mgdoc].
   DCF-VERIFY (not in LR Rel 4): this order. *)
let library_macro ctx (c : Line.control) =
  if ctx.Ctx.mac.ms_on && ctx.lib.mac && not c.Line.quoted then
    match c.Line.long with
    | Some name when not (Ctx.is_cw_name ctx name) ->
        Option.map
          (fun m -> (name, m, Line.drop_blank c.Line.long_args))
          (Library.find_macro ctx name)
    | _ -> None
  else None

let control ctx (c : Line.control) =
  let ignoring = Control.cs_ignoring ctx in
  match
    match Ctx.macro_of ctx c with
    | Some _ as r -> r
    | None -> library_macro ctx c
  with
  | Some (name, m, ops) -> Control.invoke ctx name m ops
  | None when ignoring && c.name <> "cs" -> ()
  | None -> (
      let name, ops = Control.word_of c in
      match Hashtbl.find_opt ctx.Ctx.words name with
      | Some w -> w.run ctx ops
      | None -> Ctx.warn ctx "unsupported control word .%s" name)

let plain_text ctx ~eol t =
  Gmlproc.text ctx ~plain:true { Input.had_text = false; eol } t

(* The implicit control word of a physical text line (p.281). *)
let implicit t =
  if t = "" then Some "nl"
  else if String.for_all (fun c -> c = ' ') t then Some "bl"
  else if t.[0] = ' ' then Some "lb"
  else if t.[0] = '\t' then Some "lt"
  else None

let text ctx ~physical ~continued t =
  let continued, t =
    match ctx.Ctx.chars.Chars.cont with
    | Some c when t <> "" && t.[String.length t - 1] = c ->
        (true, String.sub t 0 (String.length t - 1))
    | _ -> (continued, t)
  in
  let eol = not continued in
  if Control.cs_ignoring ctx then
    (* only the GML tags of the line; the document builder is muted
       ([Ctx.sync_mute]), so only their APFs' side effects remain *)
    begin if ctx.gml.tag_scan <> Ctx.Tags_off then plain_text ctx ~eol t
    end
  else
    match if physical then implicit t else None with
    | None -> plain_text ctx ~eol t
    | Some w -> (
        match if ctx.mac.ms_on then Macro.find ctx.mac.store w else None with
        | Some m ->
            if w = "lb" || w = "lt" then
              ignore
                (Input.push_residual ctx.input t ctx.loc
                   { Input.had_text = true; eol });
            Control.invoke ctx w m t
        | None -> (
            (* natively (p.90-91): .lb/.lt are a break, then the line; .bl
             is a .sp; .nl only cancels a continuation.  In no-fill mode
             ([.fo off], [.nf on]: every input line is an output line) the
             break is implied, and a blank or null line is kept as an
             empty text line (EXT for .nl: files written by modern
             editors have null lines where CMS had blank ones). *)
            let nofill = not ctx.fmt.Ctx.fill in
            match w with
            | "lb" | "lt" ->
                if not nofill then Hints.implicit ctx w "";
                plain_text ctx ~eol t
            | _ ->
                if nofill then plain_text ctx ~eol t else Hints.implicit ctx w t
            ))

(* [.su n]: substitution is on for the next [n] input lines. *)
let count_subst_line ctx mode =
  if mode = Ctx.Raw && ctx.Ctx.subst.lines > 0 then begin
    ctx.subst.lines <- ctx.subst.lines - 1;
    if ctx.subst.lines = 0 then ctx.subst.on <- false
  end

(* [.li] (LR p.230-231): literal lines are text even when they begin
   with the control word indicator, a blank or a tab: no control word,
   no implicit word ([.lb .lt .bl .nl], p.281), no separator split.  They
   are substituted and scanned for GML tags like other text lines
   (p.231 r2).  In literal mode only [.li off] is a control word. *)
let literal_line ctx mode s =
  let on = mode = Ctx.Force_subst || ctx.Ctx.subst.on in
  (* a literal line is an input line for [.su n] too *)
  count_subst_line ctx mode;
  let s = if on then Subst.string ~defer:true ctx s else s in
  text ctx ~physical:false ~continued:false s

let li ctx ops =
  match String.lowercase_ascii (Scan.trim_spaces ops) with
  | "" -> ctx.Ctx.literal <- 1
  | "on" -> ctx.literal <- -1
  | "off" -> ctx.literal <- 0
  | o -> (
      match int_of_string_opt o with
      | Some n when n >= 0 -> ctx.literal <- n
      | _ -> text ctx ~physical:false ~continued:false (Scan.lstrip_spaces ops))

let literal_off ctx s =
  match Line.classify ctx.Ctx.chars s with
  | Line.Control c ->
      c.name = "li"
      && String.lowercase_ascii (Scan.trim_spaces (Line.operands c)) = "off"
  | _ -> false

(* Deferred references (running headings, [Doc.symref]) stay in text:
   a text line, the fields of [.sx], the line of [.ce .ri .us .up .uc]
   and [.ct].  Every other control word line, a macro call too, has them
   replaced by their values: its operands are not text put out where the
   heading is placed ([.if], [.se], [.sk] ...). *)
let text_words = [ "sx"; "ce"; "ri"; "us"; "up"; "uc"; "ct" ]

let keep_symrefs ctx (c : Line.control) =
  Ctx.macro_of ctx c = None
  && library_macro ctx c = None
  && List.mem c.Line.name text_words
  &&
  match
    String.lowercase_ascii
      (Scan.trim_spaces (Doc.strip_symrefs ctx.Ctx.doc (Line.operands c)))
  with
  | "on" | "off" -> false
  | o -> c.Line.name = "ct" || c.Line.name = "sx" || int_of_string_opt o = None

let strip_symrefs ctx head =
  if not (Chars.has_sr head) then head
  else
    match Line.classify ctx.Ctx.chars head with
    | Line.Control c when not (keep_symrefs ctx c) ->
        Doc.strip_symrefs ctx.Ctx.doc head
    | _ -> head

(* Steps 3, 5 and 6 of a line that is substituted already (or not to be
   substituted). *)
let dispatch ctx ~physical ~substituted s =
  let ch = ctx.Ctx.chars in
  match Line.classify ch s with
  | Line.Comment _ | Line.Label _ -> ()
  | Line.Control _ | Line.Text _ -> (
      let head, rest = Line.split ch ~is_cw:(is_cw ctx) s in
      Option.iter
        (fun r ->
          Input.push_back ctx.input ~kind:(Input.Split substituted) r ctx.loc)
        rest;
      ctx.subst.line_substituted <- substituted;
      match Line.classify ch (strip_symrefs ctx head) with
      | Line.Comment _ | Line.Label _ -> ()
      | Line.Control c -> control ctx c
      | Line.Text t -> text ctx ~physical ~continued:(rest <> None) t)

(* Step 3 for a label line: the text after the label, from its first
   non-blank character, is the next input line (LR p.60). *)
let after_label ctx rest =
  let i = Scan.skip_spaces rest 0 in
  if i < String.length rest then
    Input.push_back ctx.Ctx.input ~kind:Input.Source
      (String.sub rest i (String.length rest - i))
      ctx.loc

(* Step 4, then the rest. *)
let substitute_and_dispatch ctx mode s =
  match Line.classify ctx.Ctx.chars s with
  | Line.Comment _ -> () (* step 3: never substituted *)
  | Line.Label (_, rest) -> after_label ctx rest
  | Line.Control _ | Line.Text _ -> (
      (* a new input line: no questions yet (Ctx.pass.line_queries; with .su
         off a .se asks while it substitutes its own operands) *)
      ctx.Ctx.pass.line_queries <- [];
      let force = mode = Ctx.Force_subst in
      let on = force || ctx.subst.on in
      count_subst_line ctx mode;
      if not on then
        dispatch ctx ~physical:(mode = Ctx.Raw) ~substituted:false s
      else
        match Subst.line ctx s with
        | [] -> ()
        | first :: more ->
            Input.push_back_list ctx.input
              (List.map (fun l -> (l, ctx.loc, Input.Split true)) more);
            dispatch ctx ~physical:(mode = Ctx.Raw) ~substituted:true first)

let process ctx mode s =
  match ctx.Ctx.mac.capture with
  | Some cap ->
      if mode = Ctx.Raw && ends_definition ctx s then
        Control.end_capture ctx cap
      else if mode = Ctx.Raw && starts_definition ctx s then begin
        Control.end_capture ctx cap;
        ctx.process ctx mode s
      end
      else cap.cbody <- s :: cap.cbody
  | None -> (
      match mode with
      | Ctx.Residual p ->
          if not (Control.cs_ignoring ctx) then
            Gmlproc.text ctx ~plain:false p s
      | Ctx.Split b -> dispatch ctx ~physical:false ~substituted:b s
      | (Ctx.Raw | Ctx.Force_subst) when ctx.literal <> 0 ->
          if literal_off ctx s then ctx.literal <- 0
          else begin
            if ctx.literal > 0 then ctx.literal <- ctx.literal - 1;
            literal_line ctx mode s
          end
      | Ctx.Raw | Ctx.Force_subst -> substitute_and_dispatch ctx mode s)

(* -set sym=val: global symbols, set before the first line; for a
   system symbol, the value it has throughout (-set '$PDEV=4250'). *)
let install_sets ctx =
  List.iter
    (fun (k, v) -> ignore (Ctx.Sym.set ctx k v))
    (Symbols.date_symbols ());
  List.iter
    (fun (k, v) ->
      if Symbols.is_local k then Ctx.error ctx "-set %s: not a global symbol" k
      else if Ctx.Sym.is_system ctx k then
        ctx.Ctx.sys_sets <- (Symbols.norm k, v) :: ctx.Ctx.sys_sets
      else
        Control.check_name ctx "-set" k (fun () ->
            match Ctx.Sym.set ctx k v with
            | Ok () -> ()
            | Error e -> Ctx.error ctx "-set: %s" e))
    ctx.Ctx.sets

let check_balance ctx =
  Option.iter
    (fun cap ->
      Ctx.error_at ctx cap.Ctx.cfrom
        ".dm %s on without .dm off (definition ignored)" cap.Ctx.cname)
    ctx.mac.capture;
  List.iter
    (fun e ->
      Ctx.warn ctx ".cs %d on without .cs %d off (opened at %s)" e.Ctx.section
        e.Ctx.section
        (Loc.to_string e.Ctx.cs_from))
    (List.rev ctx.cs.open_);
  ctx.mac.capture <- None;
  ctx.cs.open_ <- [];
  Ctx.sync_mute ctx

(* One line of the input: its location, then [process] in its mode. *)
let process_line ctx (s, loc, kind) =
  ctx.Ctx.loc <- loc;
  process ctx
    (match kind with
    | Input.Source -> Ctx.Raw
    | Input.Residual p -> Ctx.Residual p
    | Input.Split b -> Ctx.Split b)
    s

(* Process lines until the input stack is empty. *)
let rec drain ctx =
  match Input.next_line ctx.Ctx.input with
  | None -> ()
  | Some line ->
      process_line ctx line;
      drain ctx

let run ctx =
  install_sets ctx;
  let rec loop () =
    drain ctx;
    (* the epifile: the rest of the profile after its .ef (p.51) *)
    match ctx.epifile with
    | Some (path, lines, idx) ->
        ctx.epifile <- None;
        Input.push_file_at ctx.input path lines idx;
        loop ()
    | None -> ()
  in
  loop ();
  check_balance ctx

(** Process the file [path] now, line by line like an imbedded file, on an empty
    input stack (before [run]: the coupling files of the pass model, [Aux]);
    returns when the file has ended. *)
let imbed_now ctx path =
  match Input.imbed ctx.Ctx.input ("(" ^ path ^ ")") with
  | Error e -> Ctx.error ctx "%s" e
  | Ok _ -> drain ctx

let symval_node = Node.N.symval

let word_names =
  "li" :: (Control.names @ Gmlproc.names @ Emit.names @ Hints.names)

(** A context with the native control words installed. *)
let create ?include_path ?(sets = []) ?(libs = []) ?max_go
    ?(undef_tags = Ctx.Undef_text) ?(pass = 1) ?(passes = 1) () =
  let ctx = Ctx.create ?include_path () in
  ctx.process <- process;
  ctx.sets <- sets;
  ctx.lib.dirs <- libs;
  List.iter
    (fun d ->
      if not (Sys.file_exists d && Sys.is_directory d) then
        Ctx.warn ctx "-lib %s: not a directory" d)
    ctx.lib.dirs;
  Option.iter (fun n -> ctx.mac.max_go <- n) max_go;
  ctx.gml.undef_tags <- undef_tags;
  ctx.pass.current <- pass;
  ctx.pass.total <- passes;
  (* a change of a symbol referred to in a running heading or footing
     (Doc.tracked) is the hint gml:symval with its new value, substituted
     as the reference is (Subst.deferred); as written when it is removed:
     the reference is then unresolved (LR p.316) *)
  ctx.symval <-
    (fun ctx name ->
      Doc.hint ctx.doc symval_node.Node.name
        [
          ("name", name);
          ( "value",
            match Ctx.Sym.get ctx name with
            | Some v -> Subst.string ctx v
            | None -> String.make 1 ctx.chars.Chars.symbol ^ name );
          ("break", "no");
        ]);
  Control.install ctx;
  Gmlproc.install ctx;
  Emit.install ctx;
  Hints.install ctx;
  Ctx.register ctx "li" li;
  ctx

(** Push the main input file onto the stack; returns false on open error. *)
let load_input ctx name =
  match Input.imbed ctx.Ctx.input name with
  | Ok _ -> true
  | Error e ->
      Ctx.error ctx "%s" e;
      false

(** Push the profile file onto the stack (above the input, so it runs first; its
    [.ef] leaves an epifile); returns false on open error. *)
let load_profile ctx name =
  match Input.imbed ctx.Ctx.input name with
  | Ok id ->
      ctx.profile_id <- id;
      true
  | Error e ->
      Ctx.error ctx "%s" e;
      false

(** Close the document; returns the root node. *)
let finish ctx =
  let root, unclosed = Doc.finish ctx.Ctx.doc in
  (* elements that are implicitly closable ([.xd]) close silently *)
  List.iter
    (fun n -> Ctx.warn ctx "element %s not closed at end of input" n)
    unclosed;
  root

(** Serialize the symbol and TOC carry-over file for the next pass. *)
let dump_symbols ctx =
  Symbols.file
    (Symbols.dump ~pages:ctx.Ctx.pass.page_syms ctx.syms @ Toc.dump ctx.toc)

let has_errors ctx = ctx.Ctx.diag.Loc.errors > 0
let return_code ctx = Loc.return_code ctx.Ctx.diag
