"use client";

import type { Locale } from "@4b/web-common/locale";
import type { Text } from "@4b/web-common/text";
import { useActionState } from "react";

import { photoFields, vehicleTypes } from "../../../../lib/test_driver_form";
import { type NewDriverState, createDriver } from "./actions";

const maxSide = 1600;

function toJpeg(
  width: number,
  height: number,
  draw: (context: CanvasRenderingContext2D) => void,
): Promise<File> {
  const canvas = document.createElement("canvas");
  canvas.width = width;
  canvas.height = height;
  const context = canvas.getContext("2d")!;
  context.fillStyle = "white";
  context.fillRect(0, 0, width, height);
  draw(context);
  return new Promise((resolve, reject) =>
    canvas.toBlob(
      (blob) =>
        blob
          ? resolve(new File([blob], "photo.jpg", { type: blob.type }))
          : reject(new Error("no image")),
      "image/jpeg",
      0.8,
    ),
  );
}

/** Drawn again, as in the app: smaller, upright, and without the camera's data. */
async function redraw(file: File) {
  const image = await createImageBitmap(file);
  const scale = Math.min(1, maxSide / Math.max(image.width, image.height));
  const width = Math.max(1, Math.round(image.width * scale));
  const height = Math.max(1, Math.round(image.height * scale));
  return toJpeg(width, height, (context) =>
    context.drawImage(image, 0, 0, width, height),
  );
}

/** Stands in for a photo that wasn't chosen, and says so. */
const placeholder = (label: string) =>
  toJpeg(1000, 640, (context) => {
    context.strokeRect(20, 20, 960, 600);
    context.fillStyle = "black";
    context.textAlign = "center";
    context.font = "bold 160px sans-serif";
    context.fillText("TEST", 500, 330);
    context.font = "48px sans-serif";
    context.fillText(label, 500, 440, 900);
  });

export function NewDriverForm({
  locale,
  text,
}: {
  locale: Locale;
  text: Text;
}) {
  const label = ({ kind, side, name }: (typeof photoFields)[number]) => {
    const document = text[`document_${kind}`];
    return name === kind
      ? document
      : `${document}: ${side === "front" ? text.frontSide : text.backSide}`;
  };
  const [state, action, pending] = useActionState(
    async (
      _previous: NewDriverState,
      form: FormData,
    ): Promise<NewDriverState> => {
      for (const field of photoFields) {
        const file = form.get(field.name);
        try {
          form.set(
            field.name,
            file instanceof File && file.size > 0
              ? await redraw(file)
              : await placeholder(label(field)),
          );
        } catch {
          return { error: "photo" };
        }
      }
      try {
        return await createDriver(form);
      } catch (error) {
        // Next.js moves to another page by throwing.
        if (error instanceof Error && "digest" in error) throw error;
        return { error: "testDriver" };
      }
    },
    {},
  );
  const { created, error } = state;
  return (
    <>
      {created && (
        <div role="status" className="saved">
          <p>
            {created.approved ? text.testDriverReady : text.testDriverSent}{" "}
            <bdi>{created.name}</bdi>
          </p>
          <dl className="facts">
            <div>
              <dt>{text.testPhone}</dt>
              <dd>
                <bdi dir="ltr">{created.phone}</bdi>
              </dd>
            </div>
            <div>
              <dt>{text.testCode}</dt>
              <dd>
                <bdi dir="ltr">{created.code}</bdi>
              </dd>
            </div>
          </dl>
          <p>{text.testWait}</p>
          <a className="link" href={`/${locale}/drivers/${created.id}`}>
            {text.openDriver}
          </a>
        </div>
      )}
      <form action={action}>
        <input type="hidden" name="locale" value={locale} />
        <label htmlFor="name">{text.fullNameOptional}</label>
        <p id="name-hint" className="hint">
          {text.fullNameHint}
        </p>
        <input
          id="name"
          name="name"
          dir="auto"
          maxLength={100}
          autoComplete="off"
          aria-describedby="name-hint"
        />
        <label htmlFor="vehicle">{text.vehicle}</label>
        <select id="vehicle" name="vehicle">
          {vehicleTypes.map((type) => (
            <option key={type} value={type}>
              {text[`vehicleType_${type}`]}
            </option>
          ))}
        </select>
        <label className="check">
          <input type="checkbox" name="approve" defaultChecked />
          {text.approveNow}
        </label>
        <details>
          <summary>{text.realPhotos}</summary>
          <p className="hint">{text.realPhotosHint}</p>
          {photoFields.map((field) => (
            <div key={field.name}>
              <label htmlFor={field.name}>{label(field)}</label>
              <input
                id={field.name}
                name={field.name}
                type="file"
                accept="image/*"
              />
            </div>
          ))}
        </details>
        {error && (
          <p role="alert">
            {error === "photo" ? text.error_photo : text.error_test_driver}
          </p>
        )}
        <button type="submit" disabled={pending}>
          {pending ? text.creatingDriver : text.createDriver}
        </button>
      </form>
    </>
  );
}
