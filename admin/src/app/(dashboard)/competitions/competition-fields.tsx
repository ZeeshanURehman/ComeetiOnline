import { Field, inputClass } from "@/components/ui";
import type { Competition } from "@/lib/competitions";
import { isoToPktInput } from "@/lib/format";

/** Shared fields for the create and edit forms. */
export function CompetitionFields({ value, disabled }: { value?: Competition; disabled?: boolean }) {
  return (
    <fieldset disabled={disabled} className="grid gap-4 md:grid-cols-2">
      <Field label="Title">
        <input name="title" required minLength={3} maxLength={120} defaultValue={value?.title} className={inputClass} />
      </Field>
      <Field label="Prize">
        <input name="prize_title" required maxLength={120} defaultValue={value?.prize_title} className={inputClass} />
      </Field>
      <Field label="Prize value (PKR)" hint="Whole rupees, e.g. 150000">
        <input name="prize_value_pkr" type="number" min={1} step={1} required defaultValue={value?.prize_value_pkr} className={inputClass} />
      </Field>
      <Field label="Maximum participants" hint="Leave empty for no limit">
        <input name="max_participants" type="number" min={1} step={1} defaultValue={value?.max_participants ?? ""} className={inputClass} />
      </Field>
      <Field label="Opens (Pakistan time)">
        <input name="opens_at" type="datetime-local" required defaultValue={value ? isoToPktInput(value.opens_at) : undefined} className={inputClass} />
      </Field>
      <Field label="Closes (Pakistan time)">
        <input name="closes_at" type="datetime-local" required defaultValue={value ? isoToPktInput(value.closes_at) : undefined} className={inputClass} />
      </Field>
      <Field label="Featured position" hint="1–5 to show in the Home carousel; empty for none">
        <input name="featured_rank" type="number" min={1} max={5} defaultValue={value?.featured_rank ?? ""} className={inputClass} />
      </Field>
      <div className="md:col-span-2">
        <Field label="Description">
          <textarea name="description" rows={4} maxLength={5000} defaultValue={value?.description} className={inputClass} />
        </Field>
      </div>
    </fieldset>
  );
}
