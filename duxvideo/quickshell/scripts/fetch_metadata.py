#!/usr/bin/env python3
import argparse
import datetime
import html
import json
import re
import subprocess
import sys
import urllib.parse

UA = "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36"


def http_get(url: str, timeout: int = 8, connect_timeout: int = 4, retries: int = 1, headers: list[str] | None = None) -> str:
    cmd = [
        "curl", "-4", "-fsSL",
        "--connect-timeout", str(connect_timeout),
        "--max-time", str(timeout),
        "-A", UA,
        "-H", "Accept-Language: en-US,en;q=0.9",
    ]
    if retries > 0:
        cmd += ["--retry", str(retries), "--retry-delay", "1"]
    for h in (headers or []):
        cmd += ["-H", h]
    cmd.append(url)
    res = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout * (retries + 1) + 5)
    if res.returncode != 0:
        raise RuntimeError(res.stderr.strip() or f"curl exit {res.returncode}")
    return res.stdout


def http_post_json(url: str, payload: dict, timeout: int = 8, connect_timeout: int = 4, headers: list[str] | None = None) -> str:
    cmd = [
        "curl", "-4", "-fsSL",
        "--connect-timeout", str(connect_timeout),
        "--max-time", str(timeout),
        "-A", UA,
        "-H", "Content-Type: application/json",
        "-H", "Accept: application/json",
    ]
    for h in (headers or []):
        cmd += ["-H", h]
    cmd += ["-d", json.dumps(payload), url]
    res = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout + 4)
    if res.returncode != 0:
        raise RuntimeError(res.stderr.strip() or f"curl exit {res.returncode}")
    return res.stdout


COUNTRY_NAMES = {
    "GBR": "United Kingdom", "GB": "United Kingdom", "UK": "United Kingdom",
    "USA": "United States", "US": "United States",
    "JPN": "Japan", "JP": "Japan",
    "FRA": "France", "FR": "France",
    "KOR": "South Korea", "KR": "South Korea",
    "IND": "India", "IN": "India",
    "CAN": "Canada", "CA": "Canada",
    "DEU": "Germany", "DE": "Germany",
    "ESP": "Spain", "ES": "Spain",
    "ITA": "Italy", "IT": "Italy",
    "AUS": "Australia", "AU": "Australia",
    "CHN": "China", "CN": "China",
    "TWN": "Taiwan", "TW": "Taiwan",
    "BRA": "Brazil", "BR": "Brazil",
    "MEX": "Mexico", "MX": "Mexico",
}


def format_country(code: str) -> str:
    c = (code or "").strip().upper()
    return COUNTRY_NAMES.get(c, c)


def clean_html(s: str) -> str:
    s = re.sub(r"<[^>]+>", " ", s or "")
    s = html.unescape(s)
    return re.sub(r"\s+", " ", s).strip()


def parse_season_query(query: str) -> tuple[str, int]:
    sm = re.search(r"\b(?:S|Season)\s*(\d+)\b", query, flags=re.I)
    season_num = int(sm.group(1)) if sm else 0
    clean_q = re.sub(r"\b(?:S|Season)\s*\d+\b", "", query, flags=re.I)
    clean_q = re.sub(r"\s+", " ", clean_q).strip() or query.strip()
    return clean_q, season_num


def rank_by_title(results: list[dict], query: str) -> list[dict]:
    ql = query.lower().strip()
    tokens = [t for t in re.split(r"\W+", ql) if len(t) > 1]

    def score_item(it: dict) -> tuple:
        title = (it.get("title") or "").lower()
        exact = 0 if title == ql else 1
        starts = 0 if title.startswith(ql) else 1
        contains = 0 if ql in title else 1
        tok_hits = sum(1 for t in tokens if t in title)
        # Prefer series when user asked for a season
        return (exact, starts, contains, -tok_hits, -len(it.get("description") or ""))

    return sorted(results, key=score_item)


def fetch_jikan_api(query: str) -> dict | None:
    try:
        url = f"https://api.jikan.moe/v4/anime?q={urllib.parse.quote(query)}&limit=8"
        data = json.loads(http_get(url, timeout=4, connect_timeout=2, retries=0))
        items = data.get("data") or []
        if not items:
            return None
        results = []
        for it in items:
            synopsis = re.sub(r"\s*\[Written by MAL Rewrite\]\s*", "", it.get("synopsis") or "").strip()
            aired_from = (it.get("aired") or {}).get("from") or ""
            season = it.get("season") or ""
            year = it.get("year") or ""
            premiered = f"{season.upper()} {year}".strip() if season or year else ""
            results.append({
                "source": "Jikan (MAL)",
                "provider": "jikan",
                "title": it.get("title_english") or it.get("title") or "",
                "description": synopsis,
                "coverUrl": ((it.get("images") or {}).get("jpg") or {}).get("large_image_url") or "",
                "genres": ", ".join(g["name"] for g in (it.get("genres") or []) if g.get("name")),
                "country": "Japan",
                "premiered": premiered,
                "startDate": aired_from[:10].replace("-", ".") if aired_from else "",
                "duration": it.get("duration") or "",
                "episodes": str(it["episodes"]) if it.get("episodes") else "",
                "score": str(it["score"]) if it.get("score") else "",
                "studios": ", ".join(s["name"] for s in (it.get("studios") or []) if s.get("name")),
            })
        results = rank_by_title(results, query)
        first = dict(results[0])
        first["results"] = results
        return first
    except Exception:
        return None


def fetch_mal_videos(mal_url: str) -> list[dict]:
    media = []
    if not mal_url:
        return media
    try:
        vurl = mal_url.rstrip("/") + "/video"
        vpage = http_get(vurl, timeout=6, connect_timeout=3, retries=0)
        ids = re.findall(r'https://i\.ytimg\.com/vi/([A-Za-z0-9_-]+)/', vpage)
        seen = set()
        for vid in ids:
            if vid in seen:
                continue
            seen.add(vid)
            media.append({
                "name": f"Trailer {len(media) + 1}",
                "type": "Trailer",
                "image": f"https://i.ytimg.com/vi/{vid}/hqdefault.jpg",
            })
            if len(media) >= 8:
                break
    except Exception:
        pass
    return media


def fetch_mal_detail(mal_url: str, base_res: dict | None = None) -> dict:
    res = dict(base_res or {})
    if not mal_url:
        return res
    try:
        page = http_get(mal_url, timeout=8, connect_timeout=4, retries=0)
        m_en = re.search(r'class="title-english[^"]*">([^<]+)', page)
        if m_en and m_en.group(1).strip():
            res["title"] = html.unescape(m_en.group(1)).strip()
        m_desc = re.search(r'itemprop="description"[^>]*>(.*?)</p>', page, re.S)
        if m_desc:
            desc = re.sub(r"\s*\[Written by MAL Rewrite\]\s*", "", clean_html(m_desc.group(1))).strip()
            if desc:
                res["description"] = desc
        m_img = re.search(r'property="og:image"\s+content="([^"]+)"', page)
        if m_img:
            res["coverUrl"] = m_img.group(1).strip()
        genres = re.findall(r'itemprop="genre"[^>]*>([^<]+)', page)
        if genres:
            res["genres"] = ", ".join(dict.fromkeys(html.unescape(g).strip() for g in genres if g.strip()))
        m_score = re.search(r'itemprop="ratingValue"[^>]*>([^<]+)', page)
        if m_score:
            sc = m_score.group(1).strip()
            if sc and sc != "N/A":
                res["score"] = sc
        m_prem = re.search(r'Premiered:</span>\s*<a[^>]*>([^<]+)', page)
        if m_prem:
            res["premiered"] = html.unescape(m_prem.group(1)).strip().upper()
        m_aired = re.search(r'Aired:</span>\s*([^<]+)', page)
        if m_aired:
            aired_txt = clean_html(m_aired.group(1))
            start_part = aired_txt.split(" to ")[0].strip()
            if start_part and start_part != "Not available":
                res["startDate"] = start_part
            if not res.get("premiered"):
                ym = re.search(r"\b(\d{4})\b", start_part)
                if ym:
                    res["premiered"] = ym.group(1)
        m_dur = re.search(r'Duration:</span>\s*([^<]+)', page)
        if m_dur:
            dur = clean_html(m_dur.group(1)).rstrip(".")
            if dur and dur != "Unknown":
                res["duration"] = dur
        m_eps = re.search(r'Episodes:</span>\s*([^<]+)', page)
        if m_eps:
            ep_txt = clean_html(m_eps.group(1))
            if ep_txt and ep_txt.lower() != "unknown" and re.match(r"^\d+$", ep_txt):
                res["episodes"] = ep_txt
        m_st = re.search(r'Studios:</span>(.*?)</div>', page, re.S)
        if m_st:
            studios = re.findall(r'>([^<]+)</a>', m_st.group(1))
            if studios:
                res["studios"] = ", ".join(html.unescape(s).strip() for s in studios if s.strip() and s.strip() != "add some")
        trailers = fetch_mal_videos(mal_url)
        if trailers:
            res["media"] = trailers
        res["country"] = res.get("country") or "Japan"
        res["source"] = "MAL"
    except Exception:
        pass
    return res


def fetch_jikan(query: str) -> dict | None:
    # Try Jikan API first, fall back directly to MyAnimeList if api.jikan.moe is unreachable
    res = fetch_jikan_api(query)
    if res:
        return res
    try:
        clean_q, _ = parse_season_query(query)
        url = f"https://myanimelist.net/search/prefix.json?type=anime&keyword={urllib.parse.quote(clean_q)}&v=1"
        data = json.loads(http_get(url, timeout=8, connect_timeout=4, retries=0))
        cats = data.get("categories") or []
        items = cats[0].get("items") if cats else []
        if not items:
            return None
        results = []
        for it in items:
            mal_url = it.get("url") or ""
            img = (it.get("image_url") or "").replace("/r/116x180/", "/")
            img = img.split("?")[0] if img else ""
            payload = it.get("payload") or {}
            aired = str(payload.get("aired") or "")
            ym = re.search(r"\b(\d{4})\b", aired)
            results.append({
                "source": "MAL",
                "provider": "jikan",
                "mediaType": (payload.get("media_type") or "").lower(),
                "title": html.unescape(it.get("name") or "").strip(),
                "description": "",
                "coverUrl": img,
                "genres": "",
                "country": "Japan",
                "premiered": ym.group(1) if ym else "",
                "startDate": aired.split(" to ")[0].strip() if aired else "",
                "duration": "",
                "score": str(payload.get("score") or "").replace("N/A", "").strip(),
                "studios": "",
                "malUrl": mal_url,
            })
        results = rank_by_title(results, clean_q)[:8]
        first = fetch_mal_detail(results[0].get("malUrl", ""), results[0])
        first["results"] = results
        return first
    except Exception:
        return None


def format_iso_date(iso: str) -> str:
    m = re.match(r"^(\d{4})-(\d{2})-(\d{2})", (iso or "").strip())
    if not m:
        return iso or ""
    try:
        dt = datetime.date(int(m.group(1)), int(m.group(2)), int(m.group(3)))
        return dt.strftime("%B %-d, %Y")
    except Exception:
        return iso


def fetch_livechart_visuals(anime_id: str) -> list[dict]:
    media = []
    try:
        vpage = http_get(f"https://www.livechart.me/anime/{anime_id}/videos", timeout=6, connect_timeout=3, retries=0)
        yt_urls = re.findall(r'https://i\.ytimg\.com/vi/([A-Za-z0-9_-]+)/maxresdefault\.jpg', vpage)
        seen_yt = set()
        for vid in yt_urls:
            if vid in seen_yt:
                continue
            seen_yt.add(vid)
            media.append({"name": f"Trailer {len(media) + 1}", "type": "Trailer", "image": f"https://i.ytimg.com/vi/{vid}/maxresdefault.jpg"})
            if len(media) >= 6:
                break
    except Exception:
        pass
    try:
        vpage = http_get(f"https://www.livechart.me/anime/{anime_id}/visuals", timeout=6, connect_timeout=3, retries=0)
        urls = re.findall(r'https://u\.livechart\.me/(?:anime/visual|anime_visuals/local_version)/\d+/image/[^"\'\s,<>]+/large\.jpg', vpage)
        seen = set()
        idx = 1
        for u in urls:
            if u in seen:
                continue
            seen.add(u)
            media.append({"name": f"Visual {idx}", "type": "Visual", "image": u})
            idx += 1
            if len(media) >= 16:
                break
    except Exception:
        pass
    return media


def fetch_livechart_franchise(fid: str, current_id: str = "") -> list[dict]:
    seasons = []
    try:
        fpage = http_get(f"https://www.livechart.me/franchises/{fid}", timeout=8, connect_timeout=4, retries=0)
        seen = set()
        idx = 1
        for m in re.finditer(r'data-anime-item-id="(\d+)"([^>]*)>(.*?)(?=data-anime-item-id="|\Z)', fpage, re.S):
            aid = m.group(1)
            if aid in seen:
                continue
            seen.add(aid)
            attrs = m.group(2)
            chunk = m.group(3)[:2000]
            m_en = re.search(r'data-anime-item-english-title="([^"]*)"', attrs)
            m_rom = re.search(r'data-anime-item-romanized-native-title="([^"]*)"', attrs)
            title = html.unescape((m_en.group(1) if m_en and m_en.group(1).strip() else (m_rom.group(1) if m_rom else ""))).strip()
            if not title:
                continue
            m_img = re.search(r'https://u\.livechart\.me/anime/' + re.escape(aid) + r'/poster_image/[^"\'\s,<>]+/large\.jpg', chunk) or re.search(r'https://u\.livechart\.me/anime/' + re.escape(aid) + r'/poster_image/[^"\'\s,<>]+', chunk)
            m_pv = re.search(r'data-anime-item-premiere-value="(\d+)"', attrs)
            sdate = ""
            prem = ""
            if m_pv:
                try:
                    dt = datetime.datetime.fromtimestamp(int(m_pv.group(1)), tz=datetime.timezone.utc)
                    sdate = dt.strftime("%B %-d, %Y")
                    prem = str(dt.year)
                except Exception:
                    pass
            seasons.append({
                "number": idx,
                "name": title,
                "title": title,
                "coverUrl": m_img.group(0) if m_img else "",
                "startDate": sdate,
                "premiered": prem,
                "livechartId": aid,
            })
            idx += 1
    except Exception:
        pass
    return seasons


def fetch_livechart_detail(anime_id: str, base_res: dict | None = None) -> dict:
    res = dict(base_res or {})
    if not anime_id:
        return res
    try:
        page = http_get(f"https://www.livechart.me/anime/{anime_id}", timeout=8, connect_timeout=4, retries=0)
        for m in re.finditer(r'<script[^>]*type="application/ld\+json"[^>]*>(.*?)</script>', page, re.S):
            try:
                ld = json.loads(m.group(1))
            except Exception:
                continue
            if not isinstance(ld, dict) or ld.get("@type") not in ("TVSeries", "Movie", "TVSeason", "CreativeWorkSeries"):
                continue
            alts = ld.get("alternateName") or []
            if isinstance(alts, list) and alts and not re.search(r"[\u3040-\u30ff\u4e00-\u9faf]", str(alts[0])):
                res["title"] = str(alts[0]).strip()
            elif ld.get("name") and not res.get("title"):
                res["title"] = str(ld["name"]).strip()
            if ld.get("description"):
                res["description"] = clean_html(str(ld["description"]))
            if ld.get("image"):
                res["coverUrl"] = str(ld["image"]).strip()
            genres = ld.get("genre") or []
            if isinstance(genres, list) and genres:
                res["genres"] = ", ".join(str(g) for g in genres if g)
            dp = str(ld.get("datePublished") or "").strip()
            if dp:
                res["startDate"] = format_iso_date(dp)
                ym = re.search(r"\d{4}", dp)
                if ym and not res.get("premiered"):
                    res["premiered"] = ym.group(0)
            pcs = ld.get("productionCompany") or []
            if isinstance(pcs, list) and pcs:
                st_names = [p.get("name") for p in pcs if isinstance(p, dict) and p.get("name")]
                if st_names:
                    res["studios"] = ", ".join(st_names)
            ar = ld.get("aggregateRating") or {}
            if isinstance(ar, dict) and ar.get("ratingValue"):
                res["score"] = str(ar["ratingValue"])
            if ld.get("numberOfEpisodes"):
                res["episodes"] = str(ld["numberOfEpisodes"])
            break

        # Run time / duration
        m_rt = re.search(r'Run time</div>\s*<div[^>]*>([^<]+)</div>', page, re.I)
        if m_rt:
            rt = clean_html(m_rt.group(1))
            if re.match(r"^\d+m$", rt):
                res["duration"] = rt[:-1] + " min"
            elif rt and rt != "?":
                res["duration"] = rt

        # Season/year premiered (e.g. "Spring 2019")
        m_prem = re.search(r'lc-link-hover">\s*((?:Winter|Spring|Summer|Fall)\s+\d{4})\s*</a>', page, re.I)
        if m_prem:
            res["premiered"] = m_prem.group(1).strip().upper()

        # Visuals -> media tab
        media = fetch_livechart_visuals(anime_id)
        if media:
            res["media"] = media

        # Franchise -> seasons tab
        m_fid = re.search(r'href="/franchises/(\d+)"', page)
        if m_fid:
            seasons = fetch_livechart_franchise(m_fid.group(1), anime_id)
            if seasons:
                res["seasons"] = seasons
                for s in seasons:
                    if s.get("livechartId") == str(anime_id):
                        res["selectedSeason"] = s["number"]
                        break

        res["country"] = res.get("country") or "Japan"
        res["livechartId"] = str(anime_id)
        res["source"] = "LiveChart.me"
    except Exception:
        pass
    return res


def fetch_livechart(query: str) -> dict | None:
    try:
        clean_q, _ = parse_season_query(query)
        url = f"https://www.livechart.me/search?q={urllib.parse.quote(clean_q)}"
        page = http_get(url, timeout=8, connect_timeout=4, retries=0)
        results = []
        seen_ids = set()
        for m in re.finditer(r'data-anime-item-id="(\d+)"([^>]*)>(.*?)(?=data-anime-item-id="|\Z)', page, re.S):
            aid = m.group(1)
            if aid in seen_ids:
                continue
            seen_ids.add(aid)
            attrs = m.group(2)
            chunk = m.group(3)[:1500]
            m_en = re.search(r'data-anime-item-english-title="([^"]*)"', attrs)
            m_rom = re.search(r'data-anime-item-romanized-native-title="([^"]*)"', attrs)
            title = html.unescape((m_en.group(1) if m_en and m_en.group(1).strip() else (m_rom.group(1) if m_rom else ""))).strip()
            if not title:
                continue
            m_img = re.search(r'https://u\.livechart\.me/anime/' + re.escape(aid) + r'/poster_image/[^"\'\s,]+/large\.jpg', chunk) or re.search(r'https://u\.livechart\.me/anime/' + re.escape(aid) + r'/poster_image/[^"\'\s,]+', chunk)
            results.append({
                "source": "LiveChart.me",
                "provider": "livechart",
                "title": title,
                "description": "",
                "coverUrl": m_img.group(0) if m_img else "",
                "genres": "",
                "country": "Japan",
                "premiered": "",
                "startDate": "",
                "duration": "",
                "score": "",
                "studios": "",
                "livechartId": aid,
            })
        if not results:
            return None
        results = rank_by_title(results, clean_q)[:8]
        first = fetch_livechart_detail(results[0]["livechartId"], results[0])
        first["results"] = results
        return first
    except Exception:
        return None


def fetch_tmdb_detail(link_path: str, base_res: dict | None = None, season_num: int = 0) -> dict:
    res = dict(base_res or {})
    if not link_path:
        return res
    try:
        detail = http_get("https://www.themoviedb.org" + link_path, timeout=6, connect_timeout=3, retries=0)
        genres = re.findall(r'href="/genre/[^"]+">([^<]+)</a>', detail)
        if genres:
            res["genres"] = ", ".join(dict.fromkeys(html.unescape(g).strip() for g in genres))
        m_score = re.search(r'data-percent="([0-9.]+)"', detail)
        if m_score:
            pct = float(m_score.group(1))
            if pct > 0:
                res["score"] = f"{pct / 10:.1f}"
        if not res.get("score") or not res.get("genres"):
            m_ld = re.search(r'<script type="application/ld\+json">\s*(\{.*?\})\s*</script>', detail, re.S)
            if m_ld:
                try:
                    ld = json.loads(m_ld.group(1))
                    if not res.get("genres") and ld.get("genre"):
                        g = ld["genre"]
                        res["genres"] = ", ".join(g) if isinstance(g, list) else str(g)
                    if not res.get("score") and isinstance(ld.get("aggregateRating"), dict):
                        rv = ld["aggregateRating"].get("ratingValue")
                        if rv:
                            res["score"] = str(rv)
                except Exception:
                    pass
        m_rt = re.search(r'<span class="runtime">\s*([^<]+?)\s*</span>', detail, re.S)
        if m_rt:
            res["duration"] = clean_html(m_rt.group(1))
        if not res.get("studios"):
            nets = re.findall(r'href="/network/[^"]+"[^>]*>(?:<img[^>]+alt="([^"]+)"|([^<]+))', detail)
            net_names = [clean_html(a or b) for a, b in nets if (a or b).strip()]
            if net_names:
                res["studios"] = ", ".join(dict.fromkeys(net_names))

        # Parse Cast & Characters from TMDB detail page
        cast_list = []
        for card in re.split(r'<li[^>]+class="card"[^>]*>', detail)[1:17]:
            m_actor = re.search(r'<p><a[^>]+href="/person/[^"]+"[^>]*>([^<]+)</a></p>', card)
            m_char = re.search(r'<p class="character">([^<]+)</p>', card)
            m_pimg = re.search(r'https://media\.themoviedb\.org/t/p/[^"\'\s]+', card)
            if m_actor:
                cast_list.append({
                    "name": html.unescape(m_actor.group(1)).strip(),
                    "role": html.unescape(m_char.group(1)).strip() if m_char else "Cast",
                    "image": m_pimg.group(0) if m_pimg else "",
                })
        if cast_list:
            res["cast"] = cast_list
            chars = [{"name": c["role"], "role": c["name"], "image": c["image"]} for c in cast_list if c["role"] and c["role"] != "Cast"]
            if chars:
                res["characters"] = chars

        media_items = []
        if res.get("coverUrl"):
            media_items.append({"name": "Poster", "type": "Poster", "image": res["coverUrl"]})
        for bg in re.findall(r'https://media\.themoviedb\.org/t/p/w1920_and_h800_multi_faces/[^"\'\s]+', detail)[:4]:
            media_items.append({"name": "Backdrop", "type": "Backdrop", "image": bg})
        if media_items:
            res["media"] = media_items
    except Exception:
        pass

    if link_path.startswith("/tv/"):
        try:
            seasons_page = http_get(f"https://www.themoviedb.org{link_path}/seasons", timeout=6, connect_timeout=3, retries=0)
            seasons_list = []
            blocks = re.split(r'<div[^>]+class="[^"]*season_wrapper[^"]*"', seasons_page)
            base_title = res.get("title", "")
            for blk in blocks[1:]:
                m_sn = re.search(r'href="' + re.escape(link_path) + r'/season/(\d+)"[^>]*>([^<]+)</a>', blk)
                if not m_sn:
                    continue
                snum = int(m_sn.group(1))
                sname = clean_html(m_sn.group(2))
                m_simg = re.search(r'https://media\.themoviedb\.org/t/p/[^"\'\s]+\.jpg', blk) or re.search(r'src="(/t/p/[^"]+\.jpg)"', blk)
                scover = ""
                if m_simg:
                    su = m_simg.group(1) if m_simg.lastindex else m_simg.group(0)
                    if su.startswith("/"):
                        su = "https://media.themoviedb.org" + su
                    scover = re.sub(r"/t/p/[^/]+/", "/t/p/w500/", su)
                m_sdate = re.search(r'<h4[^>]*>(.*?)</h4>', blk, re.S)
                sdate_txt = clean_html(m_sdate.group(1)) if m_sdate else ""
                m_sy = re.search(r"\d{4}", sdate_txt)
                m_sover = re.search(r'<div[^>]+class="[^"]*season_overview[^"]*"[^>]*>(.*?)</div>', blk, re.S)
                sdesc = clean_html(m_sover.group(1)) if m_sover else ""
                seasons_list.append({
                    "number": snum,
                    "name": sname,
                    "title": f"{base_title} - {sname}" if base_title else sname,
                    "coverUrl": scover or res.get("coverUrl", ""),
                    "startDate": sdate_txt.split("|")[0].strip() if sdate_txt else res.get("startDate", ""),
                    "premiered": m_sy.group(0) if m_sy else res.get("premiered", ""),
                    "description": sdesc or res.get("description", ""),
                })
            if seasons_list:
                res["seasons"] = seasons_list
                if season_num > 0:
                    matched = next((x for x in seasons_list if x["number"] == season_num), None)
                    if matched:
                        res["title"] = matched["title"]
                        res["coverUrl"] = matched["coverUrl"]
                        res["startDate"] = matched["startDate"]
                        res["premiered"] = matched["premiered"]
                        res["description"] = matched["description"]
                        res["selectedSeason"] = season_num
        except Exception:
            pass
    return res


def fetch_tmdb(query: str, label: str = "TMDB") -> dict | None:
    try:
        clean_q, season_num = parse_season_query(query)
        url = f"https://www.themoviedb.org/search?query={urllib.parse.quote(clean_q)}"
        # Short connect timeout so ISP-blocked TMDB fails over to TheTVDB immediately
        page = http_get(url, timeout=5, connect_timeout=3, retries=0)
        cards = page.split('class="comp:media-card')[1:9]
        if not cards:
            return None
        results = []
        for card in cards:
            card = card[:5000]
            m_link = re.search(r'href="(/(?:tv|movie)/[^"]+)"', card)
            m_title = re.search(r'<h2[^>]*>\s*<span>([^<]+)</span>', card) or re.search(r'alt="([^"]+)"', card)
            m_date = re.search(r'<span class="release_date[^"]*">([^<]+)</span>', card)
            m_over = re.search(r'<div class="mt-4[^"]*">\s*<p>(.*?)</p>', card, re.S)
            m_img = re.search(r'https://media\.themoviedb\.org/t/p/[^"\'\s]+', card)
            title = html.unescape(m_title.group(1)).strip() if m_title else ""
            if not title:
                continue
            start_d = html.unescape(m_date.group(1)).strip() if m_date else ""
            ym = re.search(r"\d{4}", start_d)
            link_path = m_link.group(1) if m_link else ""
            results.append({
                "source": label,
                "provider": "tmdb",
                "mediaType": "movie" if link_path.startswith("/movie/") else "tv",
                "title": title,
                "description": clean_html(m_over.group(1)) if m_over else "",
                "coverUrl": re.sub(r"/t/p/[^/]+/", "/t/p/w500/", m_img.group(0)) if m_img else "",
                "genres": "",
                "country": "",
                "premiered": ym.group(0) if ym else "",
                "startDate": start_d,
                "duration": "",
                "score": "",
                "studios": "",
                "linkPath": link_path,
            })
        if not results:
            return None
        results = rank_by_title(results, clean_q)
        first = fetch_tmdb_detail(results[0].get("linkPath", ""), results[0], season_num)
        first["results"] = results
        return first
    except Exception:
        return None


def fetch_thetvdb_seasons(slug: str, base_res: dict | None = None, season_num: int = 0) -> dict:
    res = dict(base_res or {})
    if not slug:
        return res
    try:
        page = http_get(f"https://thetvdb.com/series/{slug}", timeout=10, connect_timeout=4, retries=1)
        m_rt = re.search(r'Average Runtime.*?<span[^>]*>([^<]+)</span>', page, re.S) or re.search(r'Runtime.*?<span[^>]*>([^<]+)</span>', page, re.S)
        if m_rt and not res.get("duration"):
            res["duration"] = clean_html(m_rt.group(1))
        if not res.get("genres"):
            g_list = re.findall(r'href="/genres/[^"]+">([^<]+)</a>', page)
            if g_list:
                res["genres"] = ", ".join(dict.fromkeys(clean_html(g) for g in g_list if g.strip()))
        if not res.get("studios"):
            m_net = re.search(r'Original Network.*?<a[^>]*>([^<]+)</a>', page, re.S)
            if m_net:
                res["studios"] = clean_html(m_net.group(1))
        if not res.get("country"):
            m_cnt = re.search(r'Country.*?<span[^>]*>([^<]+)</span>', page, re.S)
            if m_cnt:
                res["country"] = format_country(clean_html(m_cnt.group(1)))

        # Parse Cast, Characters, Crew from #castcrew tab panes
        def parse_tvdb_people(pane_id: str, default_role: str = "", limit: int = 16) -> list[dict]:
            m_pane = re.search(rf'id="{pane_id}"[^>]*>(.*?)</div>\s*</div>\s*</div>', page, re.S)
            if not m_pane:
                idx_p = page.find(f'id="{pane_id}"')
                if idx_p == -1:
                    return []
                chunk = page[idx_p : idx_p + 25000]
            else:
                chunk = m_pane.group(1)
            people = []
            for card in re.split(r'<div class="thumbnail">', chunk)[1 : limit + 1]:
                m_h3 = re.search(r'<h3[^>]*>(.*?)</h3>', card, re.S)
                if not m_h3:
                    continue
                h3_txt = m_h3.group(1)
                m_small = re.search(r'<small[^>]*>(.*?)</small>', h3_txt, re.S)
                role = clean_html(m_small.group(1)) if m_small else default_role
                name = clean_html(re.sub(r'<small[^>]*>.*?</small>', '', h3_txt, flags=re.S))
                m_img = re.search(r'https://artworks\.thetvdb\.com/banners/[^\s"\'\)]+\.(?:jpg|png|webp)', card)
                if name:
                    people.append({"name": name, "role": role, "image": m_img.group(0) if m_img else ""})
            return people

        cast_list = parse_tvdb_people("people-actor", "Cast", 16)
        if cast_list:
            res["cast"] = cast_list
            chars = []
            for p in cast_list:
                r = re.sub(r"^as\s+", "", p.get("role") or "", flags=re.I).strip()
                if r and r.lower() != "cast":
                    chars.append({"name": r, "role": p["name"], "image": p.get("image") or ""})
            if chars:
                res["characters"] = chars

        crew_list = (
            parse_tvdb_people("people-director", "Director", 6)
            + parse_tvdb_people("people-writer", "Writer", 6)
            + parse_tvdb_people("people-crew", "Crew", 6)
        )
        if crew_list:
            res["crew"] = crew_list[:16]

        # Collect Artwork / Media items
        media_items = []
        seen_urls = set()
        if res.get("coverUrl"):
            media_items.append({"name": "Poster", "type": "Poster", "image": res["coverUrl"]})
            seen_urls.add(res["coverUrl"])
        for u in re.findall(r'https://artworks\.thetvdb\.com/banners/(?:v4/series/\d+/(?:posters|backgrounds|banners)|series/\d+/(?:posters|backgrounds|banners))/[^\s"\')]+\.jpg', page):
            if u not in seen_urls and len(media_items) < 12:
                seen_urls.add(u)
                mtype = "Background" if "background" in u else ("Banner" if "banner" in u else "Poster")
                media_items.append({"name": mtype, "type": mtype, "image": u})
        if media_items:
            res["media"] = media_items
        nums = sorted({int(n) for n in re.findall(r'/series/' + re.escape(slug) + r'/seasons/official/(\d+)', page)})
        nums = [n for n in nums if n > 0]
        if nums:
            base_title = res.get("title", "")
            season_ep_map = {}
            for m_sr in re.finditer(r'/seasons/official/(\d+)[^>]*>.*?</a>(.*?)</tr>', page, re.S):
                sn_i = int(m_sr.group(1))
                tds = re.findall(r'<td[^>]*>(.*?)</td>', m_sr.group(2), re.S)
                if tds:
                    last_txt = clean_html(tds[-1])
                    if re.match(r"^\d+$", last_txt):
                        season_ep_map[sn_i] = last_txt
            seasons_list = [{
                "number": n,
                "name": f"Season {n}",
                "title": f"{base_title} - Season {n}" if base_title else f"Season {n}",
                "tvdbSlug": slug,
                "coverUrl": res.get("coverUrl", ""),
                "startDate": res.get("startDate", ""),
                "premiered": res.get("premiered", ""),
                "description": res.get("description", ""),
                "episodes": season_ep_map.get(n, ""),
            } for n in nums]
            res["seasons"] = seasons_list
            total_eps = sum(int(v) for k, v in season_ep_map.items() if k > 0 and v.isdigit())
            if total_eps > 0 and season_num <= 0:
                res["episodes"] = str(total_eps)
            if season_num > 0 and season_num in nums:
                s_data = fetch_thetvdb_season_detail(slug, season_num, res)
                res["title"] = s_data.get("title", res.get("title", ""))
                res["coverUrl"] = s_data.get("coverUrl", res.get("coverUrl", ""))
                res["startDate"] = s_data.get("startDate", res.get("startDate", ""))
                res["premiered"] = s_data.get("premiered", res.get("premiered", ""))
                res["description"] = s_data.get("description", res.get("description", ""))
                if s_data.get("episodes"):
                    res["episodes"] = s_data["episodes"]
                elif season_ep_map.get(season_num):
                    res["episodes"] = season_ep_map[season_num]
                res["selectedSeason"] = season_num
                for s_entry in seasons_list:
                    if s_entry["number"] == season_num:
                        s_entry.update({
                            "coverUrl": res["coverUrl"],
                            "startDate": res["startDate"],
                            "premiered": res["premiered"],
                            "description": res["description"],
                            "episodes": s_data.get("episodes", s_entry.get("episodes", "")),
                        })
    except Exception:
        pass
    return res


def fetch_thetvdb_season_detail(slug: str, season_num: int, base_res: dict | None = None) -> dict:
    res = dict(base_res or {})
    base_title = (base_res or {}).get("title") or ""
    base_title = re.sub(r"\s*-\s*Season\s*\d+$", "", base_title, flags=re.I).strip()
    try:
        page = http_get(f"https://thetvdb.com/series/{slug}/seasons/official/{season_num}", timeout=10, connect_timeout=4, retries=1)
        m_img = re.search(r'https://artworks\.thetvdb\.com/banners/[^\s"\']*seasons/[^\s"\']*\.jpg', page, re.I) or re.search(r'https://artworks\.thetvdb\.com/banners/v4/season/[^\s"\']*posters/[^\s"\']*\.jpg', page, re.I)
        if m_img:
            res["coverUrl"] = m_img.group(0)
        # Look for Episode 1's air date inside the episodes table + count rows
        m_tbody = re.search(r'<tbody[^>]*>(.*?)</tbody>', page, re.S)
        if m_tbody:
            tb = m_tbody.group(1)
            ep_rows = len(re.findall(r'<tr\b', tb))
            if ep_rows > 0:
                res["episodes"] = str(ep_rows)
            m_ep_date = re.search(r'((?:January|February|March|April|May|June|July|August|September|October|November|December)\s+\d{1,2},\s+\d{4})', tb)
            if m_ep_date:
                res["startDate"] = m_ep_date.group(1).strip()
                ym = re.search(r"\d{4}", res["startDate"])
                if ym:
                    res["premiered"] = ym.group(0)
        # Season overview / description if present
        m_sdesc = re.search(r'<div[^>]+class="[^"]*change_translation_text[^"]*"[^>]*data-language="eng"[^>]*>(.*?)</div>', page, re.S)
        if m_sdesc:
            sdesc = clean_html(m_sdesc.group(1))
            if sdesc:
                res["description"] = sdesc
        if base_title:
            res["title"] = f"{base_title} - Season {season_num}"
        res["selectedSeason"] = season_num
        res["source"] = f"TheTVDB (S{season_num})"
    except Exception:
        pass
    return res


def fetch_thetvdb(query: str) -> dict | None:
    try:
        clean_q, season_num = parse_season_query(query)
        payload = {"requests": [{"indexName": "TVDB", "params": {"query": clean_q, "hitsPerPage": 15}}]}
        raw = http_post_json(
            "https://api4.thetvdb.com/web/search/queries",
            payload,
            timeout=10,
            connect_timeout=4,
            headers=["Origin: https://thetvdb.com", "Referer: https://thetvdb.com/"],
        )
        data = json.loads(raw)
        hits = ((data.get("results") or [{}])[0]).get("hits") or []
        results = []
        for h in hits:
            oid = h.get("objectID") or ""
            if not (oid.startswith("series-") or oid.startswith("movie-")):
                continue
            translations = h.get("translations") or {}
            overviews = h.get("overviews") or {}
            title = (translations.get("eng") or h.get("name") or "").strip()
            if not title:
                continue
            overview = (overviews.get("eng") or h.get("overview") or "").strip()
            fa = (h.get("first_air_date") or "").strip()
            year = str(h.get("year") or (fa[:4] if fa else ""))
            is_series = oid.startswith("series-")
            slug = h.get("slug") or ""
            genres = h.get("genres") or []
            if isinstance(genres, list):
                genres_str = ", ".join(str(g) for g in genres if g)
            else:
                genres_str = str(genres)
            net = h.get("latest_network") or h.get("network") or ""
            if not net and isinstance(h.get("companies"), list) and h["companies"]:
                net = ", ".join(str(c) for c in h["companies"][:2] if c)
            results.append({
                "source": "TheTVDB",
                "provider": "thetvdb",
                "mediaType": "tv" if is_series else "movie",
                "title": title,
                "description": clean_html(overview),
                "coverUrl": h.get("image_url") or h.get("image") or "",
                "genres": genres_str,
                "country": format_country(h.get("country") or ""),
                "premiered": year,
                "startDate": fa.replace("-", ".") if fa else year,
                "duration": "",
                "score": "",
                "studios": net,
                "tvdbSlug": slug if is_series else "",
            })
        if not results:
            return None
        results = rank_by_title(results, clean_q)[:8]
        first = dict(results[0])
        if first.get("tvdbSlug"):
            first = fetch_thetvdb_seasons(first["tvdbSlug"], first, season_num)
        first["results"] = results
        return first
    except Exception:
        return None


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--type", choices=["anime", "nonanime"], required=True)
    ap.add_argument("--priority", default="jikan")
    ap.add_argument("--tmdb-detail", default="")
    ap.add_argument("--tvdb-detail", default="")
    ap.add_argument("--tvdb-season", default="")
    ap.add_argument("--livechart-detail", default="")
    ap.add_argument("--mal-detail", default="")
    ap.add_argument("--base-title", default="")
    ap.add_argument("query", nargs="?", default="")
    args = ap.parse_args()

    if args.tmdb_detail:
        print(json.dumps(fetch_tmdb_detail(args.tmdb_detail, {"title": args.base_title} if args.base_title else None)))
        return 0
    if args.tvdb_detail:
        print(json.dumps(fetch_thetvdb_seasons(args.tvdb_detail, {"title": args.base_title} if args.base_title else None)))
        return 0
    if args.tvdb_season and ":" in args.tvdb_season:
        slug, snum = args.tvdb_season.rsplit(":", 1)
        print(json.dumps(fetch_thetvdb_season_detail(slug, int(snum), {"title": args.base_title} if args.base_title else None)))
        return 0
    if args.livechart_detail:
        print(json.dumps(fetch_livechart_detail(args.livechart_detail, {"title": args.base_title} if args.base_title else None)))
        return 0
    if args.mal_detail:
        print(json.dumps(fetch_mal_detail(args.mal_detail, {"title": args.base_title} if args.base_title else None)))
        return 0

    result = None
    fallback_note = ""
    if args.type == "anime":
        chain = [
            ("livechart", fetch_livechart),
            ("jikan", fetch_jikan),
        ] if args.priority == "livechart" else [
            ("jikan", fetch_jikan),
            ("livechart", fetch_livechart),
        ]
        for idx, (name, fn) in enumerate(chain):
            result = fn(args.query)
            if result:
                if idx > 0 and args.priority != name:
                    fallback_note = f" (fallback)"
                break
    else:
        chain = [
            ("thetvdb", fetch_thetvdb),
            ("tmdb", fetch_tmdb),
        ] if args.priority == "thetvdb" else [
            ("tmdb", fetch_tmdb),
            ("thetvdb", fetch_thetvdb),
        ]
        for idx, (name, fn) in enumerate(chain):
            result = fn(args.query)
            if result:
                if idx > 0 and name != args.priority:
                    fallback_note = f" ({args.priority.upper()} unreachable)"
                break

    if not result:
        print(json.dumps({"error": "No match found"}))
        return 0
    if fallback_note:
        result["source"] = result.get("source", "Online") + fallback_note
    print(json.dumps(result))
    return 0


if __name__ == "__main__":
    sys.exit(main())
