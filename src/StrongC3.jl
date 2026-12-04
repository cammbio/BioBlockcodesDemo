### A Pluto.jl notebook ###
# v0.20.24

using Markdown
using InteractiveUtils

# This Pluto notebook uses @bind for interactivity. When running this notebook outside of Pluto, the following 'mock version' of @bind gives bound variables a default value (instead of an error).
macro bind(def, element)
    #! format: off
    return quote
        local iv = try Base.loaded_modules[Base.PkgId(Base.UUID("6e696c72-6542-2067-7265-42206c756150"), "AbstractPlutoDingetjes")].Bonds.initial_value catch; b -> missing; end
        local el = $(esc(element))
        global $(esc(def)) = Core.applicable(Base.get, el) ? Base.get(el) : iv(el)
        el
    end
    #! format: on
end

# ╔═╡ 7fb25a62-0335-11f0-0831-73acf400036f
# ╠═╡ show_logs = false
begin
	using Pkg
	Pkg.activate("..");
	using PlutoUI
	using BioBlockcodes, BioSequences, CairoMakie, GraphMakie
	include("Util.jl")
	btext = "ATC,GGA,CTT"
	nothing
end

# ╔═╡ bf78d69c-6506-43c6-8698-e2b5ce5f3cbe
md"# Strong C3 Codes"

# ╔═╡ ed0de604-5cad-4308-84e1-e1ac31beba64
html"""
<div>
<nav class="sc3-tabs">
	<button data-view="single"><svg viewBox="0 0 24 24"><circle cx="11" cy="11" r="7"/><path d="M20 20l-4-4"/></svg>Single code set</button>
	<button data-view="csv"><svg viewBox="0 0 24 24"><path d="M6 3h8l4 4v14H6z"/><path d="M14 3v4h4M9 12h6M9 16h6"/></svg>CSV file <span class="sc3-tab-count"></span></button>
</nav>
<script>
	const nav = currentScript.parentElement.querySelector(".sc3-tabs")
	const set = (view) => {
		document.body.dataset.sc3view = view
		nav.querySelectorAll("button").forEach((b) => b.classList.toggle("active", b.dataset.view === view))
		// back to a single code set: close the details of a CSV row
		const csv = document.querySelector(".sc3-csv")
		if (view === "single" && csv && csv.value) {
			csv.value = ""
			csv.dispatchEvent(new CustomEvent("input"))
		}
	}
	nav.querySelectorAll("button").forEach((b) => b.addEventListener("click", () => set(b.dataset.view)))
	set(document.body.dataset.sc3view ?? "single")
</script>
</div>
"""

# ╔═╡ 89173b31-6d5a-4073-9c04-003d82d1760b
PlutoUI.ExperimentalLayout.vbox([
	md"Enter a set of codons separated by commas and press **Ok**, or start with an example:",
	@bind(example, BondHTML("""<div class="sc3-examples">
		<button data-set="ATC,GGA,CTT"><b>ATC, GGA, CTT</b><span class="ok">strong C3</span></button>
		<button data-set="ACA,TGT,AGA,TCT"><b>ACA, TGT, AGA, TCT</b><span class="no">cycle of length 4</span></button>
		<button data-set="ACG,CGT,ATG,CAT"><b>ACG, CGT, ATG, CAT</b><span class="no">cycle of length 8</span></button>
		<button data-set="TTC,TCC"><b>TTC, TCC</b><span class="no">C3, but not strong</span></button>
		<button data-set="AAC,ACA"><b>AAC, ACA</b><span class="no">not 1-circular</span></button>
		<script>
			const root = currentScript.parentElement
			let val = ""
			Object.defineProperty(root, "value", { get: () => val, set: (v) => { val = v ?? "" } })
			root.querySelectorAll("button").forEach((b) => b.addEventListener("click", (e) => {
				e.preventDefault()
				val = b.dataset.set + "#" + Date.now()
				root.dispatchEvent(new CustomEvent("input"))
			}))
		</script>
	</div>""", ""))])

# ╔═╡ 8ca25967-6b32-41e2-b88e-9339aab3aba8
begin
	@bind text confirm(TextField((80,4); default = isempty(example) ? btext : String(first(split(example, '#'))),
		placeholder = "e.g. ACG, CGT, ATG, CAT"), label="Ok")
end

# ╔═╡ 173da41c-db7d-4c3d-8640-e443822b42d6
begin
	# a row chosen in the CSV table, otherwise the input field
	active_text = csv_detail isa AbstractString && !isempty(csv_detail) ? String(csv_detail) : text
	codons, red_codons, invalid_codons = parseCodonSet(active_text)
	isempty(codons) && error("No valid codon in the input field.")
	cgd = CodonGraphData(codons)
	notes = String[]
	isempty(red_codons) || push!(notes, "There are redundant entries in the input field: " * join(red_codons, ","))
	isempty(invalid_codons) || push!(notes, "These entries are not used, because they are no valid codons " *
		"(periodic codons like AAA are excluded): " * join(invalid_codons, ", "))
	isempty(notes) ? nothing : HTML("<div class='sc3-note'><b>Note</b> " * escapeHTML(join(notes, ". ")) * "</div>")
end

# ╔═╡ 5b1e6c2a-8d3f-4a7e-9c11-2f0d6e4a7b04
md"""**Upload a CSV file** with one codon set per line, codons separated by commas or semicolons. Lines starting with # and a header line are skipped.

$(@bind csvfile FilePicker([MIME("text/csv"), MIME("text/plain")]))
"""

# ╔═╡ 5b1e6c2a-8d3f-4a7e-9c11-2f0d6e4a7b05
@bind csv_detail BondHTML(let
	body = if csvfile === nothing
		"<div class='sc3-empty'><b>No file chosen yet.</b><br>Upload a CSV file above to check many codon sets at once.</div>"
	else
		mark = b -> "<td class='m $(b ? "yes" : "no")'>$(b ? "✓" : "✗")</td>"
		rows = String[]
		csv = ["codon_set;circular;comma_free;C3;1_circular;self_complementary;strong_C3;reason"]
		n_lines, n_valid, n_strong, n_unused = 0, 0, 0, 0
		for line in split(String(csvfile["data"]), '\n')
			entry = strip(line)
			(isempty(entry) || startswith(entry, "#")) && continue
			cs, _, bad = parseCodonSet(replace(String(entry), ';' => ','))
			# a first line without codons and with other letters is a header (e.g. "code") and is skipped
			is_header = n_lines == 0 && isempty(cs) && occursin(r"[^ACGTUacgtu,;\s]", entry)
			n_lines += 1
			is_header && continue
			if isempty(cs) || !isempty(bad)
				n_unused += 1
				push!(rows, "<tr class='unused'><td class='i'>–</td><td class='mono'>$(escapeHTML(entry))</td>" *
					"<td colspan='8' class='note'>not used: $(escapeHTML(join(bad, ", ")))</td></tr>")
				continue
			end
			c = CodonGraphData(cs)
			props = (is_circular(c), is_comma_free(c), is_c3(c), is_1_circular(cs), is_self_complementary(c),
				is_strong_c3(c))
			cycle = get_shortest_forbidden_cycle(cs)
			reason = props[6] ? "strong" : !props[4] ? "not 1-circular" :
				isempty(cycle) ? "G(X) has a cycle" : "cycle of length $(length(cycle)) in G′(X)"
			n_valid += 1
			n_strong += props[6]
			push!(rows, "<tr data-set='$(join(cs, ","))' data-n='$n_valid'><td class='i'>$n_valid</td>" *
				"<td class='mono'>$(join(cs, ", "))</td>" * join(mark.(props)) * "<td class='reason'>$reason</td>" *
				"<td><button class='sc3-btn small'>Details →</button></td></tr>")
			push!(csv, join(cs, ",") * ";" * join(props, ";") * ";" * reason)
		end
		"<div class='sc3-csv-head'><div class='sc3-stats'><span class='sc3-stat file'>$(escapeHTML(csvfile["name"]))</span><span class='sc3-stat'>$n_valid $(n_valid == 1 ? "code set" : "code sets")</span>" *
		"<span class='sc3-stat ok'>$n_strong strong C3</span><span class='sc3-stat no'>$(n_valid - n_strong) not strong C3</span>" *
		(n_unused > 0 ? "<span class='sc3-stat'>$n_unused $(n_unused == 1 ? "line" : "lines") not used</span>" : "") *
		"</div><button class='sc3-btn sc3-download'>⤓ Download results (CSV)</button></div>" *
		"<div class='sc3-table-wrap'><table class='sc3-table'><thead><tr><th>#</th><th>codon set</th><th>circular</th>" *
		"<th>comma-free</th><th>C3</th><th>1-circular</th><th>self-compl.</th><th>strong C3</th><th>reason</th><th></th>" *
		"</tr></thead><tbody>" * join(rows) * "</tbody></table></div>" *
		"<p class='sc3-hint'>Click a row to see its graphs and why a property fails. ✓ property holds, ✗ property fails.</p>" *
		"<textarea class='sc3-csvdata' hidden>$(escapeHTML(join(csv, "\n")))</textarea>"
	end
	"""<div class="sc3-csv">
	<div class="sc3-backbar"><button class="sc3-btn sc3-back">← Back to table</button><span class="sc3-back-info"></span><span class="sc3-back-status"></span><span class="sc3-back-hint">or press Esc</span></div>
	<div class="sc3-csv-body">$body</div>
	<script>
		const root = currentScript.parentElement
		const rows = Array.from(root.querySelectorAll("tr[data-set]"))
		const info = root.querySelector(".sc3-back-info")
		let val = ""
		const show = (v) => {
			const row = rows.find((r) => r.dataset.set === v)
			val = row ? v : ""
			root.classList.toggle("detail", val !== "")
			if (row) {
				document.body.dataset.sc3detail = "1"
				info.textContent = "Code set " + row.dataset.n + " of " + rows.length + ": " + v.split(",").join(", ")
			} else {
				delete document.body.dataset.sc3detail
			}
		}
		// the result belongs to the chosen code set only when its header shows that set (the server may still
		// be computing, or not answer at all if the page is older than the running notebook)
		const status = root.querySelector(".sc3-back-status")
		let check = null
		const watch = (v) => {
			clearInterval(check)
			status.textContent = ""
			status.classList.remove("error")
			delete document.body.dataset.sc3wait
			if (v === "") return
			const start = Date.now()
			document.body.dataset.sc3wait = "1"
			status.textContent = "computing …"
			check = setInterval(() => {
				if (document.querySelector(".sc3-result-head")?.dataset.set === v) {
					clearInterval(check)
					status.textContent = ""
					delete document.body.dataset.sc3wait
				} else if (Date.now() - start > 20000) {
					clearInterval(check)
					status.textContent = "The result was not updated. Please reload the page."
					status.classList.add("error")
				}
			}, 300)
		}
		invalidation.then(() => clearInterval(check))
		Object.defineProperty(root, "value", { get: () => val, set: (v) => { show(v ?? ""); watch(val) } })
		const send = (v) => {
			show(v)
			watch(val)
			root.dispatchEvent(new CustomEvent("input"))
			root.scrollIntoView({ behavior: "smooth", block: "start" })
		}
		rows.forEach((r) => r.addEventListener("click", () => send(r.dataset.set)))
		root.querySelector(".sc3-back").addEventListener("click", () => send(""))
		const on_key = (e) => { if (e.key === "Escape" && val !== "") send("") }
		document.addEventListener("keydown", on_key)
		invalidation.then(() => document.removeEventListener("keydown", on_key))
		root.querySelector(".sc3-download")?.addEventListener("click", () => {
			const blob = new Blob([root.querySelector(".sc3-csvdata").value], { type: "text/csv" })
			const a = document.createElement("a")
			a.href = URL.createObjectURL(blob)
			a.download = "strong_c3_results.csv"
			a.click()
			setTimeout(() => URL.revokeObjectURL(a.href), 1000)
		})
		document.querySelectorAll(".sc3-tab-count").forEach((c) => (c.textContent = rows.length || ""))
		show("")
		watch("")
	</script>
	</div>"""
end, "")

# ╔═╡ 67f7c07b-ec9f-4937-9dc6-e3e4e839e4d3
HTML("<div class='sc3-result-head' data-set='$(join(codons, ","))'><h2>Result</h2><div class='sc3-set'><span class='x'>X =</span>" *
	join(["<span class='sc3-chip'>$c</span>" for c in codons]) *
	"<span class='n'>$(length(codons)) $(length(codons) == 1 ? "codon" : "codons")</span></div></div>")

# ╔═╡ 5b1e6c2a-8d3f-4a7e-9c11-2f0d6e4a7b02
let
	props = [("circular", is_circular(cgd)), ("comma-free", is_comma_free(cgd)), ("C3", is_c3(cgd)),
		("1-circular", is_1_circular(codons)), ("self-complementary", is_self_complementary(cgd)),
		("strong C3", is_strong_c3(cgd))]
	HTML("<div class='sc3-badges'>" * join(["<span class='sc3-badge $(ok ? "yes" : "no")$(name == "strong C3" ? " main" : "")'>" *
		"<i>$(ok ? "✓" : "✗")</i>$name</span>" for (name, ok) in props]) * "</div>")
end

# ╔═╡ 83069ea1-6603-4a45-a6f7-e6d66cd39e4c
PlutoUI.ExperimentalLayout.hbox([
	md"$(@bind show_e1 Switch(default=true)) E1 edges",
	md"$(@bind show_e2 Switch(default=true)) E2 edges",
	md"$(@bind show_cycle Switch(default=true)) highlight cycle",
	md"$(@bind show_unused Switch(default=true)) unused vertices"]; class = "sc3-toolbar")

# ╔═╡ cbd8207a-c7fe-49e5-be3b-c867d665c70d
let
	witnesses = get_property_witnesses(codons)
	edge_types = get_edge_types(codons)
	cgd2 = deepcopy(cgd)
	_expand_graph!(cgd2)
	why_card = let
		w = witnesses
		path(cycle) = join(vcat(cycle, cycle[1]), " → ")
		chips(xs) = join(["<span class='sc3-chip'>$x</span>" for x in xs])
		parts = String[]
		block(title, body; ok = false) = push!(parts, "<h4 class='$(ok ? "yes" : "no")'>$title</h4>$body")
		isempty(w.g_cycle) || block("Why not circular?",
			"<p class='sub'>G(X) contains a cycle:</p><p class='path'>$(path(w.g_cycle))</p>")
		if w.comma_witness !== nothing
			x, y, z, k = w.comma_witness
			xy = x * y
			block("Why not comma-free?", "<p class='sub'>the codon $z appears in a shifted reading frame, starting at " *
				"nucleotide $k:</p><p class='path mono'>$x · $y = $(xy[1:k-1])<u>$z</u>$(xy[k+3:end])</p>")
		end
		if w.shift_witness !== nothing
			s = w.shift_witness
			block("Why not C3?", "<p class='sub'>the shifted set α$(s.shift)(X) is not circular:</p>" *
				"<div>$(chips(s.codon_set))</div><p class='sub'>its graph contains the cycle</p><p class='path'>$(path(s.cycle))</p>")
		elseif !isempty(w.g_cycle)
			block("Why not C3?", "<p class='sub'>X itself is not circular (see above)</p>")
		end
		w.shifted_pair === nothing || block("Why not 1-circular?", "<p class='sub'>two codons are cyclic shifts of " *
			"each other</p><p class='path mono'>$(w.shifted_pair[1]) and $(w.shifted_pair[2])</p>")
		isempty(w.missing_anticodons) || block("Why not self-complementary?", "<p class='sub'>anticodon not in X:</p>" *
			"<div>$(chips(["$c → $a" for (c, a) in w.missing_anticodons]))</div>")
		if is_strong_c3(cgd)
			block("Strong C3", "<p class='sub'>no cycle of length ≥ 4 in G′(X)</p>"; ok = true)
		else
			body = w.shifted_pair !== nothing ? "<p class='sub'>X is not 1-circular (see above)</p>" : ""
			cycle = w.forbidden_cycle
			if !isempty(cycle)
				rows = String[]
				for i in eachindex(cycle)
					e = (cycle[i], cycle[mod1(i + 1, length(cycle))])
					for c in string.(codons)
						e in ((c[1:1], c[2:3]), (c[1:2], c[3:3])) && push!(rows, "<tr><td class='mono'>$(e[1]) → $(e[2])</td><td class='e1'><b>$c</b> (E1)</td></tr>")
						e in ((c[2:2], c[3:3] * c[1:1]), (c[3:3] * c[1:1], c[2:2])) && push!(rows, "<tr><td class='mono'>$(e[1]) → $(e[2])</td><td class='e2'><b>$c</b> (E2)</td></tr>")
					end
				end
				body *= "<p class='sub'>cycle of length $(length(cycle)) in G′(X):</p><p class='path'>$(path(cycle))</p>" *
					"<table class='sc3-edges'><tr><th>edge</th><th>from codon</th></tr>$(join(rows))</table>"
			end
			body *= "<p class='sub'>minimal forbidden subset (no codon can be left out):</p>" *
				"<div>$(chips(string.(w.minimal_obstruction)))</div>"
			block("Why not strong C3?", body)
		end
		HTML("<div class='sc3-card sc3-why'><div class='sc3-card-head'><b>Explanation</b><span>why a property fails</span></div>" *
			join(parts) * "</div>")
	end
	options = (; layout = :circle, edge_types, show_e1, show_unused, fig_size = (440, 440), background = :transparent)
	g = plot_codon_graph(cgd; options..., highlight = show_cycle ? witnesses.g_cycle : String[])
	g2 = plot_codon_graph(cgd2; options..., show_e2, highlight = show_cycle ? witnesses.forbidden_cycle : String[])
	lay = PlutoUI.ExperimentalLayout
	card(title, sub, x) = lay.Div([HTML("<div class='sc3-card-head'><b>$title</b><span>$sub</span></div>"), x];
		class = "sc3-card")
	lay.vbox([
		lay.hbox([
			card("Codon graph G(X)", "edges from E1", g),
			card("Extended graph G′(X)", "edges from E1 and E2", g2),
			why_card]; class = "sc3-grid"),
		HTML("<div class='sc3-legend'><span><i style='background:#ffe08a'></i>nucleotide</span>" *
			"<span><i style='background:#b9d6fb'></i>dinucleotide</span><span><i class='dash'></i>does not occur in X</span>" *
			"<span><i class='line' style='background:#4dabf7'></i>E1 edge</span>" *
			"<span><i class='line' style='background:#ffa94d'></i>E2 edge</span>" *
			"<span><i class='line' style='background:#ff5c5c'></i>cycle that breaks the property</span></div>")])
end

# ╔═╡ 8c946d4f-ed68-4e86-be2e-126d6bc80bfb
md"**GCAT UI** v.0.1.1. (c) 2026 [cammbio institute](https://www.cammbio.th-mannheim.de) and authors mentioned in the source files."

# ╔═╡ 48c26e0a-38fc-4848-ba16-80409f87178c
# Format the web page:
# <!-- works for all submit buttons... TODO -->
html"""
<style>
	main {
		margin: 0 auto;
		max-width: 2000px;
    	padding-left: min(70px, 5%);
    	padding-right: min(70px, 5%);
		h1, h2, h3, h4, h5, h6 {font-family:sans-serif;}
	}
	textarea {
    	font-size: 16px !important;  /* Change to your desired size */
	}
	pluto-helpbox {width: 20vw;}
	input[type*="submit"] {
		width: 100px;
		height: 40px;
		background-color: #33AA33;
	}
	/* tabs: cells of the other tab are hidden, their inputs keep their values */
	body:not([data-sc3view="csv"]) pluto-cell:is([id="5b1e6c2a-8d3f-4a7e-9c11-2f0d6e4a7b04"], [id="5b1e6c2a-8d3f-4a7e-9c11-2f0d6e4a7b05"]) { display: none !important; }
	body[data-sc3view="csv"] pluto-cell:is([id="89173b31-6d5a-4073-9c04-003d82d1760b"], [id="8ca25967-6b32-41e2-b88e-9339aab3aba8"], [id="173da41c-db7d-4c3d-8640-e443822b42d6"]) { display: none !important; }
	body[data-sc3view="csv"]:not([data-sc3detail]) pluto-cell:is([id="67f7c07b-ec9f-4937-9dc6-e3e4e839e4d3"], [id="5b1e6c2a-8d3f-4a7e-9c11-2f0d6e4a7b02"], [id="83069ea1-6603-4a45-a6f7-e6d66cd39e4c"], [id="cbd8207a-c7fe-49e5-be3b-c867d665c70d"]) { display: none !important; }
	body[data-sc3detail] pluto-cell:is([id="5b1e6c2a-8d3f-4a7e-9c11-2f0d6e4a7b04"]) { display: none !important; }
	body[data-sc3wait] pluto-cell:is([id="67f7c07b-ec9f-4937-9dc6-e3e4e839e4d3"], [id="5b1e6c2a-8d3f-4a7e-9c11-2f0d6e4a7b02"], [id="83069ea1-6603-4a45-a6f7-e6d66cd39e4c"], [id="cbd8207a-c7fe-49e5-be3b-c867d665c70d"]) { opacity: 0.2; pointer-events: none; transition: opacity 0.2s; }

	:root { --sc3-accent: #1c7ed6; --sc3-ok: #2f9e44; --sc3-bad: #e03131; --sc3-font: system-ui, -apple-system, "Segoe UI", sans-serif; }
	@keyframes sc3-in { from { opacity: 0; transform: translateY(6px); } to { opacity: 1; transform: none; } }

	.sc3-tabs { display: inline-flex; gap: 4px; padding: 5px; border-radius: 14px; background: rgba(128, 128, 128, 0.13);
		margin: 14px 0 6px; }
	.sc3-tabs button { display: inline-flex; align-items: center; gap: 8px; border: none; background: transparent;
		color: var(--pluto-output-color); font: 600 14.5px var(--sc3-font); padding: 9px 18px; border-radius: 10px;
		cursor: pointer; transition: background 0.2s, box-shadow 0.2s, color 0.2s; }
	.sc3-tabs button:hover { background: rgba(128, 128, 128, 0.12); }
	.sc3-tabs button.active { background: var(--pluto-output-bg-color); color: var(--sc3-accent);
		box-shadow: 0 1px 3px rgba(0, 0, 0, 0.14), 0 6px 16px rgba(0, 0, 0, 0.06); }
	.sc3-tabs svg { width: 17px; height: 17px; fill: none; stroke: currentColor; stroke-width: 2; stroke-linecap: round;
		stroke-linejoin: round; }
	.sc3-tab-count:empty { display: none; }
	.sc3-tab-count { background: var(--sc3-accent); color: white; border-radius: 999px; font-size: 11px; padding: 1px 8px; }

	.sc3-examples { display: flex; flex-wrap: wrap; gap: 8px; margin: 2px 0 8px; }
	.sc3-examples button { display: flex; flex-direction: column; align-items: flex-start; gap: 2px; cursor: pointer;
		border: 1px solid var(--rule-color); background: var(--pluto-output-bg-color); color: var(--pluto-output-color);
		border-radius: 12px; padding: 7px 13px; font: 13px var(--sc3-font);
		transition: transform 0.15s, box-shadow 0.15s, border-color 0.15s; }
	.sc3-examples button b { font-family: ui-monospace, monospace; font-size: 13px; }
	.sc3-examples button span { font-size: 11.5px; font-weight: 600; }
	.sc3-examples button span.ok { color: var(--sc3-ok); }
	.sc3-examples button span.no { color: var(--sc3-bad); }
	.sc3-examples button:hover { transform: translateY(-2px); border-color: var(--sc3-accent);
		box-shadow: 0 6px 16px rgba(28, 126, 214, 0.18); }
	textarea { font-family: ui-monospace, monospace !important; border-radius: 12px !important; padding: 10px 14px !important;
		border: 1px solid var(--rule-color) !important; background: var(--pluto-output-bg-color) !important;
		color: var(--pluto-output-h-color) !important; transition: border-color 0.2s, box-shadow 0.2s; }
	textarea:focus { outline: none; border-color: var(--sc3-accent) !important; box-shadow: 0 0 0 4px rgba(28, 126, 214, 0.18); }
	input[type*="submit"] { border: none; border-radius: 12px; color: white; font: 700 15px var(--sc3-font); cursor: pointer;
		background: linear-gradient(180deg, #40c057, #2f9e44) !important; box-shadow: 0 4px 12px rgba(47, 158, 68, 0.3);
		transition: transform 0.15s, box-shadow 0.15s; vertical-align: top; margin-left: 8px; }
	input[type*="submit"]:hover { transform: translateY(-1px); box-shadow: 0 6px 16px rgba(47, 158, 68, 0.4); }
	.sc3-note { border-left: 4px solid #fab005; background: rgba(250, 176, 5, 0.12); border-radius: 10px;
		padding: 9px 14px; font: 14px var(--sc3-font); }

	pluto-cell:is([id="5b1e6c2a-8d3f-4a7e-9c11-2f0d6e4a7b04"]) .markdown { border: 2px dashed var(--rule-color); border-radius: 16px; padding: 18px 22px;
		background: rgba(28, 126, 214, 0.04); font-family: var(--sc3-font); }
	pluto-cell:is([id="5b1e6c2a-8d3f-4a7e-9c11-2f0d6e4a7b04"]) .markdown p:last-child { margin-bottom: 0; }
	input[type="file"]::file-selector-button { border: none; border-radius: 10px; padding: 8px 16px; margin-right: 12px;
		background: var(--sc3-accent); color: white; font: 600 14px var(--sc3-font); cursor: pointer; }
	.sc3-csv { font: 14px var(--sc3-font); animation: sc3-in 0.3s ease both; scroll-margin-top: 80px; }
	.sc3-csv.detail .sc3-csv-body, .sc3-csv:not(.detail) .sc3-backbar { display: none; }
	.sc3-empty { border-radius: 16px; padding: 26px; text-align: center; opacity: 0.7; border: 1px dashed var(--rule-color); }
	.sc3-csv-head { display: flex; align-items: center; justify-content: space-between; gap: 12px; flex-wrap: wrap; margin: 4px 0 10px; }
	.sc3-stats { display: flex; gap: 8px; flex-wrap: wrap; }
	.sc3-stat { border-radius: 999px; padding: 4px 12px; background: rgba(128, 128, 128, 0.13); font-weight: 600; font-size: 13px; }
	.sc3-stat.ok { color: var(--sc3-ok); background: rgba(64, 192, 87, 0.14); }
	.sc3-stat.no { color: var(--sc3-bad); background: rgba(255, 107, 107, 0.12); }
	.sc3-btn { border: 1px solid var(--rule-color); background: var(--pluto-output-bg-color); color: var(--pluto-output-color);
		border-radius: 10px; padding: 7px 14px; font: 600 13.5px var(--sc3-font); cursor: pointer;
		transition: border-color 0.15s, color 0.15s, background 0.15s; }
	.sc3-btn:hover { border-color: var(--sc3-accent); color: var(--sc3-accent); }
	.sc3-btn.small { padding: 3px 10px; font-size: 12.5px; white-space: nowrap; }
	.sc3-table-wrap { border: 1px solid var(--rule-color); border-radius: 16px; overflow: auto; max-height: 70vh;
		box-shadow: 0 2px 12px rgba(0, 0, 0, 0.04); }
	.sc3-table { border-collapse: separate !important; border-spacing: 0; width: 100% !important; margin: 0 !important;
		display: table !important; font-size: 13.5px; }
	.sc3-table th { position: sticky; top: 0; z-index: 1; background: var(--pluto-output-bg-color); text-align: left;
		font-size: 11.5px; text-transform: uppercase; letter-spacing: 0.05em; padding: 11px 12px;
		border-bottom: 1px solid var(--rule-color); white-space: nowrap; }
	.sc3-table td { padding: 8px 12px; border-bottom: 1px solid var(--rule-color); border-top: none; }
	.sc3-table tbody tr:last-child td { border-bottom: none; }
	.sc3-table tr[data-set] { cursor: pointer; transition: background 0.15s; }
	.sc3-table tr[data-set]:hover { background: rgba(28, 126, 214, 0.07); }
	.sc3-table tr[data-set]:hover .sc3-btn { border-color: var(--sc3-accent); color: var(--sc3-accent); }
	.sc3-table td.m { text-align: center; font-weight: 700; }
	.sc3-table td.m.yes { color: var(--sc3-ok); }
	.sc3-table td.m.no { color: var(--sc3-bad); opacity: 0.8; }
	.sc3-table td.i { opacity: 0.5; font-variant-numeric: tabular-nums; }
	.sc3-table .mono { font-family: ui-monospace, monospace; }
	.sc3-table .reason { opacity: 0.8; white-space: nowrap; }
	.sc3-table tr.unused td { opacity: 0.6; font-style: italic; }
	.sc3-hint { font-size: 12.5px; opacity: 0.6; margin: 8px 2px 0; }
	.sc3-backbar { display: flex; align-items: center; gap: 14px; flex-wrap: wrap; padding: 10px 14px; border-radius: 14px;
		background: rgba(28, 126, 214, 0.08); border: 1px solid rgba(28, 126, 214, 0.3); }
	.sc3-back-info { font-weight: 600; font-family: ui-monospace, monospace; }
	.sc3-back-hint { margin-left: auto; font-size: 12.5px; opacity: 0.55; }
	.sc3-back-status { font-size: 13px; opacity: 0.7; }
	.sc3-back-status.error { opacity: 1; color: var(--sc3-bad); font-weight: 600; }
	.sc3-stat.file { font-family: ui-monospace, monospace; font-weight: 500; }

	.sc3-result-head { display: flex; align-items: center; gap: 18px; flex-wrap: wrap; margin-top: 18px; font-family: var(--sc3-font); }
	.sc3-result-head h2 { margin: 0 !important; padding: 0 !important; border: none !important; }
	.sc3-set { display: flex; flex-wrap: wrap; align-items: center; gap: 2px; }
	.sc3-set .x { font-weight: 700; margin-right: 6px; font-style: italic; }
	.sc3-set .n { opacity: 0.55; font-size: 13px; margin-left: 8px; }
	.sc3-badges { display: flex; flex-wrap: wrap; gap: 8px; margin: 2px 0 6px; animation: sc3-in 0.3s ease both; }
	.sc3-badge { display: inline-flex; align-items: center; gap: 7px; font: 600 14.5px var(--sc3-font); border-radius: 999px;
		padding: 5px 14px 5px 6px; border: 1px solid; }
	.sc3-badge i { font-style: normal; display: inline-grid; place-items: center; width: 20px; height: 20px; border-radius: 50%;
		font-size: 12px; color: white; }
	.sc3-badge.yes { color: var(--sc3-ok); background: rgba(64, 192, 87, 0.12); border-color: rgba(64, 192, 87, 0.45); }
	.sc3-badge.no { color: var(--sc3-bad); background: rgba(255, 107, 107, 0.1); border-color: rgba(255, 107, 107, 0.45); }
	.sc3-badge.yes i { background: var(--sc3-ok); }
	.sc3-badge.no i { background: var(--sc3-bad); }
	.sc3-badge.main { font-size: 15.5px; padding: 6px 18px 6px 7px; color: white; border-color: transparent; }
	.sc3-badge.main.yes { background: linear-gradient(180deg, #40c057, #2f9e44); box-shadow: 0 4px 12px rgba(47, 158, 68, 0.3); }
	.sc3-badge.main.no { background: linear-gradient(180deg, #fa5252, #e03131); box-shadow: 0 4px 12px rgba(224, 49, 49, 0.25); }
	.sc3-badge.main i { background: rgba(255, 255, 255, 0.25); }
	.sc3-toolbar { flex-wrap: wrap; gap: 8px; align-items: center; margin: 6px 0 4px; }
	.sc3-toolbar > * { border: 1px solid var(--rule-color); border-radius: 999px; padding: 5px 14px 5px 10px;
		font: 13.5px var(--sc3-font); background: var(--pluto-output-bg-color); }
	.sc3-toolbar .markdown { display: flex; align-items: center; gap: 8px; }
	.sc3-toolbar .markdown p { margin: 0 !important; }
	.sc3-toolbar > :nth-child(1) .pui-switch:checked { background: #4dabf7; }
	.sc3-toolbar > :nth-child(2) .pui-switch:checked { background: #ffa94d; }
	.sc3-toolbar > :nth-child(3) .pui-switch:checked { background: #ff5c5c; }
	.sc3-toolbar > :nth-child(4) .pui-switch:checked { background: #868e96; }
	.sc3-grid { flex-wrap: wrap; gap: 16px; align-items: flex-start; margin-top: 8px; }
	.sc3-card { background: var(--pluto-output-bg-color); border: 1px solid var(--rule-color); border-radius: 18px;
		padding: 12px 16px; font: 14px var(--sc3-font); box-shadow: 0 2px 14px rgba(0, 0, 0, 0.05);
		animation: sc3-in 0.35s ease both; }
	.sc3-card-head { display: flex; flex-direction: column; margin-bottom: 2px; }
	.sc3-card-head b { font-size: 15.5px; color: var(--pluto-output-h-color); }
	.sc3-card-head span { font-size: 12.5px; opacity: 0.6; }
	.sc3-why { width: 340px; }
	.sc3-why h4 { margin: 14px 0 2px; font-size: 15.5px; }
	.sc3-why h4.no { color: var(--sc3-bad); }
	.sc3-why h4.yes { color: var(--sc3-ok); }
	.sc3-why .sub { margin: 2px 0; opacity: 0.7; font-size: 13px; }
	.sc3-why .path { margin: 4px 0 10px; font-weight: 600; }
	.sc3-why .mono { font-family: ui-monospace, monospace; }
	.sc3-chip { display: inline-block; font-family: ui-monospace, monospace; font-size: 12.5px; border-radius: 999px;
		border: 1px solid rgba(128, 128, 128, 0.45); background: rgba(128, 128, 128, 0.07); padding: 1px 9px; margin: 2px 3px 2px 0; }
	.sc3-edges { font-size: 13px; margin: 4px 0 8px; }
	.sc3-edges td, .sc3-edges th { padding: 2px 10px 2px 0; }
	.sc3-edges .e1 { color: #4dabf7; }
	.sc3-edges .e2 { color: #ffa94d; }
	.sc3-legend { display: flex; flex-wrap: wrap; gap: 6px 16px; font: 12.5px var(--sc3-font); opacity: 0.75; margin: 10px 2px 0; }
	.sc3-legend i { display: inline-block; width: 12px; height: 12px; border-radius: 50%; margin-right: 6px; vertical-align: -1px; }
	.sc3-legend i.line { width: 18px; height: 3px; border-radius: 2px; vertical-align: 3px; }
	.sc3-legend i.dash { width: 9px; height: 9px; border: 1.5px dashed currentColor; }
	pluto-cell:is([id="8c946d4f-ed68-4e86-be2e-126d6bc80bfb"]) { margin-top: 28px; opacity: 0.6; font-size: 13px; text-align: center; }
</style>
"""

# ╔═╡ Cell order:
# ╟─bf78d69c-6506-43c6-8698-e2b5ce5f3cbe
# ╟─ed0de604-5cad-4308-84e1-e1ac31beba64
# ╟─89173b31-6d5a-4073-9c04-003d82d1760b
# ╟─8ca25967-6b32-41e2-b88e-9339aab3aba8
# ╟─173da41c-db7d-4c3d-8640-e443822b42d6
# ╟─5b1e6c2a-8d3f-4a7e-9c11-2f0d6e4a7b04
# ╟─5b1e6c2a-8d3f-4a7e-9c11-2f0d6e4a7b05
# ╟─67f7c07b-ec9f-4937-9dc6-e3e4e839e4d3
# ╟─5b1e6c2a-8d3f-4a7e-9c11-2f0d6e4a7b02
# ╟─83069ea1-6603-4a45-a6f7-e6d66cd39e4c
# ╟─cbd8207a-c7fe-49e5-be3b-c867d665c70d
# ╟─8c946d4f-ed68-4e86-be2e-126d6bc80bfb
# ╟─48c26e0a-38fc-4848-ba16-80409f87178c
# ╟─7fb25a62-0335-11f0-0831-73acf400036f
