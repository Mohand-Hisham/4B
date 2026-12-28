import { isLocale } from "@4b/web-common/locale";
import { Shell } from "@4b/web-common/shell";
import { getText } from "@4b/web-common/text";
import { notFound } from "next/navigation";

export default async function Page({
  params,
}: {
  params: Promise<{ locale: string }>;
}) {
  const { locale } = await params;
  if (!isLocale(locale)) notFound();
  const text = getText(locale);
  return (
    <Shell
      locale={locale}
      name={text.shareName}
      title={text.shareTitle}
      body={text.shareBody}
    />
  );
}
