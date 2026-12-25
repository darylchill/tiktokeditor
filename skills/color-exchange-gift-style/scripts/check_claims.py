#!/usr/bin/env python3
"""Flag risky wording in TikTok overlay, voiceover and caption text (English and Taglish).

Usage: check_claims.py FILE   (or pipe text on stdin)
Exit 1 if a BLOCK item is found. A word list only: a clean result is not proof of compliance.
"""
import re
import sys

RULES = [
    ("BLOCK", "disease named: treatment claims are not allowed",
     r"arthritis|rayuma|diabet\w*|cancer|kanser|high ?blood|hypertension|altapresyon|dengue|hika|asthma|goiter|\buti\b|\bsipon\b|trangkaso|\bflu\b|\bubo\b|lagnat|pulmonya|pneumonia"),
    ("BLOCK", "cure or treatment wording",
     r"(?<!hindi )\bgamot (?:sa|para)|\bcures?\b|\blunas\b|nakakagaling|nagpapagaling|\bheals?\b|\btreats?\b"),
    ("BLOCK", "discourages professional care",
     r"(?:hindi|di) (?:mo )?na (?:kailangan|kelangan) (?:ng|mag) ?-?(?:doktor|doctor|pa-?check)|no need (?:for|to see) (?:a )?doctor"),
    ("BLOCK", "guaranteed or instant result",
     r"guarantee\w*|garantisado|sigurado\w*|100% effective|\binstant\b|overnight|in \d+ days?|sa loob ng \d+ araw"),
    ("BLOCK", "weight or body-shape result",
     r"flat (?:ang|yung|na|tummy|stomach|tiyan)|pampapayat|papayat|pumayat|payat|lose weight|weight ?loss|slimming|fat ?burn\w*|debloat\w*"),
    ("BLOCK", "luck or money promised as a result",
     r"\byayaman\b|\bsusuwertehin\b|(?:will|to) (?:make|get) you rich|mananalo (?:ka|sa)"),
    ("BLOCK", "engagement bait",
     r"like for like|follow for follow|\bf4f\b|follow (?:me|back).{0,30}follow (?:you|back)"),
    ("BLOCK", "phrase barred from PH supplement ads",
     r"no approved therapeutic claims?"),
    ("REVIEW", "prevention or immunity claim: not allowed for illness",
     r"pang-? ?iwas|iwas[- ]sakit|\bprevents?\b|resistensya|\bimmun\w*"),
    ("REVIEW", "helps/relief claim: must be on the label and not name a condition",
     r"nakakatulong|nakakatanggal|nakakabawas|\brelief\b|\breduces?\b|\bboosts?\b"),
    ("REVIEW", "whitening or anti-aging result",
     r"pampaputi|puputi|pumuti|whiten\w*|anti-?aging"),
    ("REVIEW", "luck claim: word it as belief, symbol or tradition",
     r"pampa-?swerte\w*|nagbibigay ng (?:swerte|yaman)|attracts? (?:money|wealth|luck|abundance)|\bmaswerte\b"),
    ("REVIEW", "medicine: confirm seller eligibility",
     r"minoxidil|hexetidine|ketoconazole|nizoral"),
    ("REVIEW", "personal experience: must be real",
     r"proud user|gamit ko|ginagamit ko|iniinom ko|\bsa akin\b|napansin ko|dami kong gi?na(?:stos|mit)|mahihiyang|nahiyang"),
    ("REVIEW", "urgency or price: must be true and current",
     r"last day|half ?price|price ?drop|\bhabol\b|\bsale\b|buy ?\d ?(?:take|get) ?\d|\d+% off|orig(?:inal)? price|limited"),
    ("REVIEW", "official approval: verify registration",
     r"fda[- ](?:approved|registered)|doctor recommended|clinically (?:proven|tested)"),
]


def check(text):
    hits = []
    for number, line in enumerate(text.splitlines(), 1):
        for level, why, pattern in RULES:
            for match in re.finditer(pattern, line, re.IGNORECASE):
                hits.append((level, number, match.group(0), why))
    return hits


def main():
    if len(sys.argv) > 1:
        with open(sys.argv[1], encoding="utf-8") as handle:
            text = handle.read()
    else:
        text = sys.stdin.read()
    if not text.strip():
        sys.exit("No text to check.")
    hits = check(text)
    for level, number, found, why in sorted(hits):
        print(f'{level} line {number}: "{found}" - {why}')
    blocks = sum(h[0] == "BLOCK" for h in hits)
    print(f"{blocks} block, {len(hits) - blocks} review. Word list only; still read content-rules.md.")
    sys.exit(1 if blocks else 0)


if __name__ == "__main__":
    main()
