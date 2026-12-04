using BioSequences

"""
Reads a string and converts it to a vector of tuples (e.g. codons) of DNA.
"""
function parseTupleVector(text::String)
    rtext = filter(c -> c != 0x0a, text)
    rtext = filter(c -> c != '\n', rtext)
    rtext = filter(c -> c != ' ', rtext)
    rtext = uppercase(rtext)
    rtext = map(c -> c == 'U' ? 'T' : c, rtext)
    rtext = filter(c -> c in ['A', 'C', 'G', 'T', ','], rtext) # Only valid letters

    tuples_string = split(rtext, ",")
    return [LongDNA{4}(c) for c in tuples_string]
end

"""
Reads a string and converts it to a set of tuples (e.g. codons) of DNA.
"""
function parseTupleSet(text::String)
    tuples = parseTupleVector(text)

    function find_duplicates(vec)
        seen = Set{eltype(vec)}()
        duplicates = Set{eltype(vec)}()

        for item in vec
            if item in seen
                push!(duplicates, item)
            else
                push!(seen, item)
            end
        end

        return collect(duplicates)
    end

    d = find_duplicates(tuples)
    tuples_set = unique(tuples)
    return tuples_set, d
end

"""
Reads a string of codons separated by commas. Returns the valid codons without duplicates, the duplicate
entries and the entries that are no valid codons (other letters, not three letters, or periodic codons like
AAA, which BioBlockcodes does not accept). U is read as T.
"""
function parseCodonSet(text::String)
    codons = LongDNA{4}[]
    duplicates = String[]
    invalid = String[]
    for entry in split(replace(uppercase(text), 'U' => 'T'), ",")
        t = filter(c -> !isspace(c), entry)
        isempty(t) && continue
        if length(t) == 3 && all(in("ACGT"), t) && !(t[1] == t[2] == t[3])
            codon = LongDNA{4}(t)
            codon in codons ? push!(duplicates, t) : push!(codons, codon)
        else
            push!(invalid, t)
        end
    end
    return codons, duplicates, invalid
end

"""
HTML element for `@bind` whose value is set by a script in the HTML (the script defines the property `value`
of the element and sends `input` events). `initial` is the value before the first event.
"""
struct BondHTML
    html::String
    initial::Any
end

Base.show(io::IO, ::MIME"text/html", b::BondHTML) = print(io, b.html)
Base.get(b::BondHTML) = b.initial

"""
Replaces the characters &, <, >, " and ' by HTML entities, so that a text can be shown in HTML.
"""
escapeHTML(text::AbstractString) = replace(text, '&' => "&amp;", '<' => "&lt;", '>' => "&gt;", '"' => "&quot;", '\'' => "&#39;")
