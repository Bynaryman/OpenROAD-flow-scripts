all: main.pdf

main.pdf: main.tex references.bib
	latex-compile main.tex

clean:
	rm -f *.aux *.log *.bbl *.blg *.out *.pdf

.PHONY: all clean
