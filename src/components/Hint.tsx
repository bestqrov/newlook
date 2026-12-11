// Small "tip" box: a lightbulb and one helpful sentence.
import { Lightbulb } from "lucide-react"
import type { ReactNode } from "react"

export function Hint({ children, className = "" }: { children: ReactNode; className?: string }) {
  return <p className={`hint ${className}`}><Lightbulb size={18} className="mt-0.5 shrink-0" aria-hidden="true" /><span>{children}</span></p>
}
