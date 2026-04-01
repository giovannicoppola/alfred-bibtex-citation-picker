#!/bin/zsh
# Open PDF URL in browser for download (uses institutional authentication)
# Usage: download-pdf.sh <doi>
# Env vars:
#   pdf_browser - browser to use (default: "Safari"). E.g., "Google Chrome", "Firefox"

DOI="$1"
[[ -z "$DOI" ]] && echo "No DOI provided" && exit 1

BROWSER="${pdf_browser:-Safari}"

# Resolve DOI to landing page URL (strip query params for pattern matching)
LANDING_URL_RAW=$(curl -sL -o /dev/null -w "%{url_effective}" "https://doi.org/$DOI")
[[ -z "$LANDING_URL_RAW" ]] && echo "Could not resolve DOI" && exit 1
LANDING_URL="${LANDING_URL_RAW%%\?*}"

# Determine PDF URL based on publisher
PDF_URL=""
case "$LANDING_URL" in
	*nature.com/articles/*)
		PDF_URL="${LANDING_URL}.pdf"
		;;
	*science.org/doi/*|*pnas.org/doi/*|*nejm.org/doi/*)
		PDF_URL=$(echo "$LANDING_URL" | sed -E 's|/doi/(full/|abs/)?|/doi/pdf/|')
		;;
	*onlinelibrary.wiley.com/doi/*)
		PDF_URL=$(echo "$LANDING_URL" | sed 's|/doi/|/doi/pdfdirect/|')
		;;
	*cell.com/*|*thelancet.com/*)
		PII=$(echo "$LANDING_URL" | grep -oE 'S[0-9X()-]+' | head -1)
		DOMAIN=$(echo "$LANDING_URL" | grep -oE '(cell|thelancet)\.com')
		[[ -n "$PII" && -n "$DOMAIN" ]] && PDF_URL="https://www.$DOMAIN/article/$PII/pdf"
		;;
	*journals.plos.org/*)
		PDF_URL=$(echo "$LANDING_URL" | sed 's|/article?id=|/article/file?id=|')
		PDF_URL="${PDF_URL}&type=printable"
		;;
	*link.springer.com/article/*)
		PDF_URL="${LANDING_URL}.pdf"
		;;
	*academic.oup.com/*)
		# OUP: no predictable PDF URL, fetch citation_pdf_url from page
		PDF_URL=$(curl -sL -m 15 "$LANDING_URL" | grep -oE 'citation_pdf_url"?\s+content="[^"]+"' | head -1 | grep -oE 'https?://[^"]+')
		;;
esac

# Fallback: try citation_pdf_url meta tag
if [[ -z "$PDF_URL" ]]; then
	PDF_URL=$(curl -sL -m 15 "$LANDING_URL" | grep -oE 'citation_pdf_url"?\s+content="[^"]+"' | head -1 | grep -oE 'https?://[^"]+')
fi

# Last fallback: use the landing URL
[[ -z "$PDF_URL" ]] && PDF_URL="$LANDING_URL"

# Open in chosen browser
open -a "$BROWSER" "$PDF_URL"

echo "$PDF_URL"
