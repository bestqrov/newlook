import { COUNTRIES, citiesOf, currencyWord } from "@/lib/countries"
import { Hint } from "@/components/Hint"
import { useEffect, useState } from "react"
import { ArrowLeft, Clock, MapPin, Search, Wallet } from "lucide-react"
import { useTranslation } from "react-i18next"
import { api, qs } from "@/lib/api"
import { ANY_STYLE, CATEGORIES as categories, STYLES_BY_CATEGORY, waLink } from "@/lib/catalog"
import LiveBadge from "@/components/profile/LiveBadge"
import type { Live } from "@/lib/business-types"

type Result = { id: string; name: string; category: string; city: string; country?: string; phone: string; service: string; price: number; live: Live | null; slotsToday?: number }

export function SmartSearch() {
  const { t } = useTranslation()
  const [country, setCountry] = useState("MA")
  const cities = citiesOf(country)
  const [city, setCity] = useState("")         // "" = all cities
  const [category, setCategory] = useState("") // "" = all specialties
  const [style, setStyle] = useState(ANY_STYLE)
  const [district, setDistrict] = useState("") // "" = all districts
  const [districts, setDistricts] = useState<string[]>([])
  const [minPrice, setMinPrice] = useState("")
  const [budget, setBudget] = useState("")
  const [availableNow, setAvailableNow] = useState(false)
  const [homeService, setHomeService] = useState(false)
  const [results, setResults] = useState<Result[] | null>(null)
  const [nearby, setNearby] = useState<Result[]>([])
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState(false)
  const styles = STYLES_BY_CATEGORY[category] ?? [ANY_STYLE]

  // Districts come from the pros of the chosen city.
  useEffect(() => {
    setDistrict(""); setDistricts([])
    if (!city) return
    let alive = true
    api<{ districts: string[] }>(`/api/districts?${qs({ city, country })}`).then((r) => { if (alive) setDistricts(r.districts) }).catch(() => {})
    return () => { alive = false }
  }, [city, country])

  const search = async (event: React.FormEvent) => {
    event.preventDefault()
    setBusy(true); setError(false); setNearby([])
    try {
      // Server returns the cheapest matching service per active business, cheapest first.
      const keyword = style === ANY_STYLE ? "" : style
      const max = Number(budget) > 0 ? Number(budget) : undefined
      const min = Number(minPrice) > 0 ? Number(minPrice) : undefined
      const r = await api<{ results: Result[] }>(`/api/search?${qs({ country, city, district, category, keyword, minPrice: min, budget: max, availableNow: availableNow ? 1 : undefined, homeService: homeService ? 1 : undefined })}`)
      setResults(r.results)
      // Nothing with these filters → suggest what exists in the same city.
      if (!r.results.length && (district || category || keyword || min || max || homeService)) {
        const alt = await api<{ results: Result[] }>(`/api/search?${qs({ country, city })}`)
        setNearby(alt.results)
      }
    } catch { setError(true); setResults(null) }
    finally { setBusy(false) }
  }

  const field = "mt-1 w-full border border-border bg-background p-3 text-sm"
  const card = (r: Result) => {
    const wa = waLink(r.phone, t("سلام، بغيت ناخد موعد عند {{name}}.", { name: r.name }), r.country ?? country)
    return <article key={r.id} className="border border-border bg-background p-5"><p className="text-xs font-semibold text-primary">{t(r.category)}</p><LiveBadge live={r.live} className="mt-2" /><h3 className="mt-1 text-2xl"><a href={`/b/${r.id}`} className="hover:text-primary">{r.name}</a></h3><p className="mt-2 flex items-center gap-1 text-sm text-muted-foreground"><MapPin size={15} />{t(r.city)}</p><p className="mt-3 flex justify-between border-t border-border pt-3 text-sm"><span>{r.service}</span><strong>{t("من")} {r.price} {t(currencyWord(r.country ?? country, "درهماً"))}</strong></p>
      {!!r.slotsToday && <p className="mt-2 flex items-center gap-1 text-sm font-semibold text-primary"><Clock size={15} />{r.slotsToday === 1 ? t("بقا موعد واحد اليوم") : t("بقاو {{count}} مواعيد اليوم", { count: r.slotsToday })}</p>}
      <a href={`/b/${r.id}`} className="mt-3 me-5 inline-flex items-center gap-2 text-sm font-semibold">{t("شوف البروفايل والأعمال")}</a>
      {wa && <a href={wa} target="_blank" rel="noreferrer" className="mt-3 inline-flex items-center gap-2 text-sm font-semibold text-primary">{t("اطلب موعداً عبر واتساب")} <ArrowLeft size={16} className="rtl:rotate-0 ltr:rotate-180" /></a>}</article>
  }

  return <section id="smart-search" className="border-b border-border bg-card py-14 md:py-20">
    <div className="mx-auto max-w-5xl px-5 sm:px-8">
      <p className="inline-flex items-center gap-2 text-sm font-semibold text-primary"><Search size={16} aria-hidden="true" />{t("بحث ذكي")}</p>
      <h2 className="mt-2 text-3xl sm:text-4xl">{t("قول شنو بغيتي وشحال كتخلص، ونلقاو ليك المكان.")}</h2>
      <form onSubmit={(event) => void search(event)} className="mt-8 grid gap-4 rounded-2xl border border-border bg-background p-5 shadow-md sm:grid-cols-2 lg:grid-cols-3">
        <label className="text-sm">{t("الدولة")}<select value={country} onChange={(e) => { setCountry(e.target.value); setCity(""); setDistrict("") }} className={field}>{COUNTRIES.map((c) => <option key={c.code} value={c.code}>{t(c.name)}</option>)}</select></label>
        <label className="text-sm">{t("المدينة")}<select value={city} onChange={(e) => setCity(e.target.value)} className={field}><option value="">{t("كل المدن")}</option>{cities.map((c) => <option key={c} value={c}>{t(c)}</option>)}</select></label>
        <label className="text-sm">{t("الحي")}<select value={district} disabled={!districts.length} onChange={(e) => setDistrict(e.target.value)} className={`${field} disabled:opacity-60`}><option value="">{t("كل الأحياء")}</option>{districts.map((d) => <option key={d} value={d}>{d}</option>)}</select></label>
        <label className="text-sm">{t("التخصص")}<select value={category} onChange={(e) => { setCategory(e.target.value); setStyle(ANY_STYLE) }} className={field}><option value="">{t("كل التخصصات")}</option>{categories.map((c) => <option key={c} value={c}>{t(c)}</option>)}</select></label>
        <label className="text-sm">{t("نوع القصة أو الخدمة")}<select value={style} disabled={styles.length < 2} onChange={(e) => setStyle(e.target.value)} className={`${field} disabled:opacity-60`}>{styles.map((c) => <option key={c} value={c}>{t(c)}</option>)}</select></label>
        <fieldset className="text-sm sm:col-span-2 lg:col-span-1"><legend>{t("الثمن")} ({t(currencyWord(country))})</legend><div className="grid grid-cols-2 gap-2">
          <div className="relative"><Wallet size={16} className="pointer-events-none absolute start-3 top-1/2 mt-0.5 -translate-y-1/2 text-primary" /><input type="number" min="0" inputMode="numeric" aria-label={t("الثمن من")} value={minPrice} onChange={(e) => setMinPrice(e.target.value)} placeholder={t("من")} className={`${field} ps-9`} /></div>
          <input type="number" min="1" inputMode="numeric" aria-label={t("الثمن إلى")} value={budget} onChange={(e) => setBudget(e.target.value)} placeholder={t("إلى")} className={field} />
        </div></fieldset>
        <div className="flex flex-wrap gap-x-6 gap-y-2 sm:col-span-2 lg:col-span-3">
          <label className="flex items-center gap-2 text-sm"><input type="checkbox" checked={availableNow} onChange={(e) => setAvailableNow(e.target.checked)} className="h-4 w-4 accent-primary" />{t("ممكن نستقبلوك دابا")}</label>
          <label className="flex items-center gap-2 text-sm"><input type="checkbox" checked={homeService} onChange={(e) => setHomeService(e.target.checked)} className="h-4 w-4 accent-primary" />{t("غير اللي كيجيو للدار")}</label>
        </div>
        <button disabled={busy} className="inline-flex items-center justify-center gap-2 rounded-full bg-primary px-5 py-3 font-semibold shadow-md transition-transform hover:-translate-y-0.5 text-primary-foreground disabled:opacity-60 sm:col-span-2 lg:col-span-3"><Search size={18} />{busy ? t("كنقلبو...") : t("ابحث")}</button>
      </form>
      <Hint className="mt-4">{t("خلي الحي فارغ باش تشوف كل الأماكن فالمدينة، وزيد الثمن إلى بغيتي تبقى فالميزانية ديالك.")}</Hint>
      {error && <p role="status" className="mt-5 text-sm text-destructive">{t("ما قدرناش نقلبو دابا. عاود المحاولة.")}</p>}
      {results && results.length > 0 && <div className="mt-6 grid gap-4 sm:grid-cols-2">{results.map(card)}</div>}
      {results && results.length === 0 && <>
        <div className="mt-6 border border-border bg-background p-6 text-center"><p className="font-display text-xl">{t("ما لقينا حتى مكان بهاد الشروط دابا.")}</p><p className="mt-2 text-sm text-muted-foreground">{t("نشر عرضك وخلي المهنيين فمدينتك يجاوبوك.")}</p><a href="/offers" className="mt-4 inline-flex items-center gap-2 bg-primary px-5 py-3 text-sm font-semibold text-primary-foreground">{t("اقترح ثمنك")} <ArrowLeft size={16} /></a></div>
        {nearby.length > 0 && <><p className="mt-8 font-semibold">{city ? t("أماكن أخرى ف{{city}}:", { city: t(city) }) : t("أماكن أخرى قد تعجبك:")}</p><div className="mt-4 grid gap-4 sm:grid-cols-2">{nearby.map(card)}</div></>}
      </>}
    </div>
  </section>
}
