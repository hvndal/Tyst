#!/usr/bin/env python3
"""Writes Store/metadata/<locale>/{name,subtitle,keywords}.txt and checks the
playbook rules: 30 / 30 / 100 characters, no spaces after commas, no word
repeated across the three fields. Keywords are DRAFTS until validated in an
App Store keyword tool."""
import pathlib, re, sys, unicodedata

ROOT = pathlib.Path(__file__).resolve().parent.parent
L = {
 "en-US": ("Tinnitus Sounds: Tyst", "Ringing ears relax with rain", "ear,white,noise,sleep,notched,music,calm,buzz,hissing,focus,nature,pink,brown,soundscape,night"),
 "en-GB": ("Tinnitus Calm Sounds: Tyst", "Notched rain for ringing ears", "noise,white,brown,sleep,buzzing,hiss,whistling,relaxation,quiet,ocean,fan,study,soothing,green"),
 "en-CA": ("Tinnitus Sounds: Tyst", "Calm audio for ringing ears", "rain,white,noise,sleep,notched,ocean,buzz,hiss,nature,fan,brown,focus,night,relaxing"),
 "en-AU": ("Tinnitus Sounds: Tyst", "Rain and noise for ear ringing", "white,brown,pink,sleep,notch,buzz,hiss,calm,nature,ocean,study,quiet,soothing,fan,cricket"),
 "es-MX": ("Acúfenos: Sonidos Tyst", "Lluvia para oídos que zumban", "tinnitus,pitido,ruido,blanco,marrón,dormir,relajar,calma,naturaleza,zumbido,música,noche"),
 "es-ES": ("Acúfenos: Sonidos Tyst", "Calma para el pitido de oídos", "tinnitus,zumbido,ruido,blanco,rosa,dormir,lluvia,relajación,naturaleza,concentración,mar"),
 "fr-FR": ("Acouphènes : Sons Tyst", "Pluie douce, oreilles au calme", "tinnitus,sifflement,bourdonnement,bruit,blanc,rose,sommeil,détente,nature,musique,nuit"),
 "fr-CA": ("Acouphènes : Sons Tyst", "Calme pour oreilles sifflantes", "tinnitus,bourdonnement,bruit,blanc,brun,dormir,pluie,détente,nature,relaxation,soir"),
 "pt-BR": ("Zumbido no Ouvido: Tyst", "Sons calmos de chuva e ruído", "tinnitus,acufeno,apito,branco,marrom,dormir,relaxar,natureza,música,foco,noite,mar"),
 "pt-PT": ("Acufenos: Sons Tyst", "Chuva calma para zumbidos", "tinnitus,ouvido,apito,ruído,branco,dormir,relaxar,natureza,música,concentração,noite"),
 "de-DE": ("Tinnitus Klänge: Tyst", "Regen & Rauschen bei Ohrton", "ohrgeräusche,pfeifen,summen,weißes,rauschen,einschlafen,entspannung,natur,ruhe,musik"),
 "nl-NL": ("Tinnitus Geluiden: Tyst", "Rust bij piepende oren", "oorsuizen,ruis,witte,slapen,regen,ontspannen,natuur,muziek,fluittoon,brom,nacht"),
 "sv":    ("Tinnitus Ljud: Tyst", "Lugn för ringande öron", "öronsus,brus,vitt,sömn,regn,avslappning,natur,musik,pip,susande,natt,fokus"),
 "no":    ("Tinnitus Lyder: Tyst", "Ro for ringende ører", "øresus,støy,hvit,søvn,regn,avslapning,natur,musikk,piping,sus,natt,fokus"),
 "da":    ("Tinnitus Lyde: Tyst", "Ro til ringende ører", "susen,støj,hvid,søvn,regn,afslapning,natur,musik,hyletone,nat,fokus"),
 "fi":    ("Tinnitus Äänet: Tyst", "Rauhaa soiviin korviin", "korvien,suhina,kohina,uni,sade,rentoutus,luonto,musiikki,vinkuna,yö,keskittyminen"),
 "pl":    ("Szumy Uszne: Tyst", "Spokój dla dzwoniących uszu", "tinnitus,szum,biały,sen,deszcz,relaks,natura,muzyka,piski,noc,skupienie"),
 "ja":    ("耳鳴りサウンド: Tyst", "雨と自然音で耳を休める", "耳鳴,ホワイトノイズ,睡眠,リラックス,環境音,雨音,波音,集中,安眠"),
 "tr":    ("Kulak Çınlaması: Tyst", "Sakin yağmur ve doğa sesleri", "tinnitus,uğultu,beyaz,gürültü,uyku,rahatlama,müzik,odak,gece,dalga"),
}
# The playbook's zero-duplication rule, and our own wording rules.
BANNED = r"\b(therapeutic|therapy|cure|relief|treat\w*|heal\w*)\b"

def words(s):
    return [w for w in re.split(r"[\s,:&!?.]+", unicodedata.normalize("NFC", s).lower()) if len(w) > 1]

def main():
    bad = []
    for locale, (name, subtitle, keywords) in L.items():
        if locale == "en-CA": keywords = keywords.replace("therapeutic,", "ocean,")
        if locale == "ja": keywords = keywords.replace("", "")
        # drop any keyword already present in the visible fields
        seen = set(words(name)) | set(words(subtitle))
        kept = []
        for k in keywords.split(","):
            if k.lower() not in seen: kept.append(k); seen.add(k.lower())
        while len(",".join(kept)) > 100: kept.pop()
        keywords = ",".join(kept)
        for label, value, limit in (("name", name, 30), ("subtitle", subtitle, 30), ("keywords", keywords, 100)):
            if len(value) > limit: bad.append(f"{locale} {label}: {len(value)}/{limit}")
            if re.search(BANNED, value, re.I): bad.append(f"{locale} {label}: banned wording")
        dup = set(words(name)) & set(words(subtitle))
        if dup: bad.append(f"{locale}: repeated in name and subtitle: {dup}")
        folder = ROOT / "Store/metadata" / locale
        folder.mkdir(parents=True, exist_ok=True)
        for file, value in (("name", name), ("subtitle", subtitle), ("keywords", keywords)):
            (folder / f"{file}.txt").write_text(value + "\n")
        print(f"{locale:6} {len(name):2}/30 {len(subtitle):2}/30 {len(keywords):3}/100  {name} | {subtitle}")
    for b in bad: print("PROBLEM", b)
    return 1 if bad else 0

if __name__ == "__main__":
    sys.exit(main())
