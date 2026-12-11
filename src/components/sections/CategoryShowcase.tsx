// Home page: the wellness specialties as colored icon tiles, with a short hint each.
import { Bath, Brush, Flower2, Hand, Scissors, Sparkles, Wind } from "lucide-react"
import type { LucideIcon } from "lucide-react"
import { useTranslation } from "react-i18next"
import { Hint } from "@/components/Hint"

const ITEMS: { name: string; hint: string; Icon: LucideIcon; tone: string }[] = [
  { name: "حلاقة رجالية", hint: "قصة، لحية وفوطة سخونة", Icon: Scissors, tone: "bg-[#F3E3DC] text-[#8A4B3C]" },
  { name: "صالون نسائي", hint: "تسريحات وعناية كاملة", Icon: Flower2, tone: "bg-[#F8DDE4] text-[#A23E5C]" },
  { name: "الشعر والتصفيف", hint: "بروتين، ليساج وصباغة", Icon: Wind, tone: "bg-[#EFE2F5] text-[#7A4A97]" },
  { name: "العناية بالبشرة", hint: "تنظيف، ماسكات وترطيب", Icon: Sparkles, tone: "bg-[#FBEBD3] text-[#9A6A1C]" },
  { name: "الأظافر", hint: "مانيكير، بيديكير وجيل", Icon: Hand, tone: "bg-[#FCE1D8] text-[#B4533A]" },
  { name: "الحمام والسبا", hint: "حمام بلدي، مساج واسترخاء", Icon: Bath, tone: "bg-[#DDEFEA] text-[#2F7564]" },
  { name: "المكياج", hint: "مكياج المناسبات والعرائس", Icon: Brush, tone: "bg-[#F6E0EC] text-[#94406E]" },
]

export function CategoryShowcase() {
  const { t } = useTranslation()
  return <section id="categories" className="soft-glow border-b border-border py-14 md:py-20">
    <div className="mx-auto max-w-7xl px-5 sm:px-8 lg:px-12">
      <p className="inline-flex items-center gap-2 text-sm font-semibold text-primary"><Sparkles size={16} aria-hidden="true" />{t("عالم العناية والجمال")}</p>
      <h2 className="mt-2 text-3xl sm:text-4xl">{t("اختار الخدمة اللي كتريحك")}</h2>
      <ul className="mt-8 grid grid-cols-2 gap-3 sm:grid-cols-3 lg:grid-cols-7">
        {ITEMS.map(({ name, hint, Icon, tone }) => <li key={name}>
          <a href="#smart-search" className="group flex h-full flex-col items-center gap-3 rounded-2xl border border-border bg-card p-5 text-center shadow-sm transition-all hover:-translate-y-1 hover:border-primary/40 hover:shadow-md">
            <span className={`grid h-14 w-14 place-items-center rounded-full ${tone} transition-transform group-hover:scale-110`}><Icon size={26} aria-hidden="true" /></span>
            <span className="font-display text-base font-bold">{t(name)}</span>
            <span className="text-xs leading-5 text-muted-foreground">{t(hint)}</span>
          </a>
        </li>)}
      </ul>
      <Hint className="mt-6 max-w-2xl">{t("نصيحة: حجز موعد قبل بنهار كيضمن ليك الوقت اللي بغيتي، خصوصاً نهار الجمعة والسبت.")}</Hint>
    </div>
  </section>
}
