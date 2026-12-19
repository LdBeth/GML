(* Low-level character, word, quote and delimiter scanning. *)

let is_space c = c = ' '

let skip_spaces s i =
  let n = String.length s in
  let rec go i = if i < n && is_space s.[i] then go (i + 1) else i in
  go i

let drop_space a =
  if a <> "" && a.[0] = ' ' then String.sub a 1 (String.length a - 1) else a

let rstrip_end s start =
  let j = ref (String.length s) in
  while !j > start && is_space s.[!j - 1] do
    decr j
  done;
  !j

let lstrip_spaces s =
  let i = skip_spaces s 0 in
  if i = 0 then s else String.sub s i (String.length s - i)

let rstrip_spaces s =
  let n = String.length s in
  let j = rstrip_end s 0 in
  if j = n then s else String.sub s 0 j

let trim_spaces s =
  let n = String.length s in
  let i = skip_spaces s 0 in
  let j = rstrip_end s i in
  if i = 0 && j = n then s else String.sub s i (j - i)

let words s = String.split_on_char ' ' s |> List.filter (( <> ) "")

let first_word s =
  let s = trim_spaces s in
  match String.index_opt s ' ' with
  | None -> (s, "")
  | Some i ->
      (String.sub s 0 i, trim_spaces (String.sub s i (String.length s - i)))

let after_word s =
  let i = skip_spaces s 0 in
  let n = String.length s in
  let j = ref i in
  while !j < n && not (is_space s.[!j]) do
    incr j
  done;
  let k = if !j < n then !j + 1 else !j in
  String.sub s k (n - k)

let close_quote s i =
  let n = String.length s and q = s.[i] in
  let rec go j =
    match String.index_from_opt s j q with
    | None -> n
    | Some j when j + 1 < n && s.[j + 1] = q -> go (j + 2)
    | Some j -> j
  in
  go (i + 1)

let unescape_range s q start stop =
  match String.index_from_opt s start q with
  | Some k when k < stop ->
      let b = Buffer.create (stop - start) in
      let rec go k =
        if k < stop then begin
          Buffer.add_char b s.[k];
          go (if s.[k] = q then k + 2 else k + 1)
        end
      in
      go start;
      Buffer.contents b
  | _ -> String.sub s start (stop - start)

let quoted_opt s i =
  let n = String.length s and q = s.[i] in
  let j = close_quote s i in
  if j >= n then None else Some (unescape_range s q (i + 1) j, j + 1)

let quoted s i =
  let n = String.length s and q = s.[i] in
  let j = close_quote s i in
  (unescape_range s q (i + 1) j, min n (j + 1))

let strip_delimited s =
  let n = String.length s in
  if n = 0 then invalid_arg "Scan.strip_delimited: empty string"
  else
    let d = s.[0] in
    let e = if n > 1 && s.[n - 1] = d then n - 1 else n in
    (d, String.sub s 1 (e - 1))
