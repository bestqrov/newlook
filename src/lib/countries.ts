// Countries, their cities, phone codes and currencies (same data as server/src/lib/countries.json).
import { createContext, useContext } from "react"
import data from "./countries.json"

export type Country = { code: string; name: string; dial: string; currency: string; cities: string[] }
export const COUNTRIES = data as Country[]
export const DEFAULT_COUNTRY = "MA"
export const countryOf = (code?: string | null): Country => COUNTRIES.find((c) => c.code === (code || DEFAULT_COUNTRY)) ?? COUNTRIES[0]
export const citiesOf = (code?: string | null) => countryOf(code).cities
/** The country whose city list holds this city (first match), for old data without a country. */
export const countryOfCity = (city: string) => COUNTRIES.find((c) => c.cities.includes(city))?.code ?? DEFAULT_COUNTRY

/** Phone example shown in the inputs. */
export const phoneExample = (code?: string | null) => (countryOf(code).code === "MA" ? "06… أو +212…" : `+${countryOf(code).dial}…`)

/** Country of the page being shown (salon page, pro space): prices use its currency. */
export const CountryContext = createContext<string>(DEFAULT_COUNTRY)
export const useCountry = () => useContext(CountryContext)
/** Currency word (Arabic key, translate with t) for a country: Morocco keeps the given dirham wording. */
export const currencyWord = (code: string | null | undefined, moroccan = "درهم") => (countryOf(code).code === "MA" ? moroccan : countryOf(code).currency)
/** Same, for the country of the current page. */
export const useCurrency = (moroccan = "درهم") => currencyWord(useCountry(), moroccan)
