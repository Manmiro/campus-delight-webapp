import { createFileRoute, Link, useNavigate } from "@tanstack/react-router";
import { useQuery } from "@tanstack/react-query";
import { useEffect, useState } from "react";
import { ArrowLeft, CheckCircle2, ChevronDown, Gift, Loader2, MailCheck } from "lucide-react";
import { toast } from "sonner";
import { publicOutletsQuery as outletsQuery } from "@/lib/catalog.queries";
import { getMyRole } from "@/lib/roles.functions";
import { acknowledgeRegistrationRewards } from "@/lib/transactions.functions";
import { useServerFn } from "@tanstack/react-start";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from "@/components/ui/select";
import { supabase } from "@/integrations/supabase/client";
import { firstNameFromFullName, greetingFirstName, hasConfirmedEmail, normalizeEmailAddress, validateSignInCredentials, validateSignInForm, validateSignUpForm, validateSignUpStepOne, type FormErrors } from "@/lib/auth-rules";
import { normalizeNigerianPhone } from "@/lib/sms-rules";
import { ThemeToggle } from "@/components/theme-toggle";
import { LegalLinks } from "@/components/legal-page";
import { WELCOME_TOKENS } from "@/lib/prd-rules";
import { PasswordInput, PasswordStrengthMeter } from "@/components/password-field";
import logoImg from "@/assets/logo";
import heroImg from "@/assets/hero-meal";
import { formatFoodieError, showFoodieError } from "@/lib/foodie-errors";
import { restoreSessionWithTimeout } from "@/lib/session-restore";
import { DiningPassPreview } from "@/components/dining-pass-preview";

const searchSchema = {
  validateSearch: (search: Record<string, unknown>): { mode?: string; ref?: string; session?: string } => {
    const out: { mode?: string; ref?: string; session?: string } = {};
    if (typeof search["mode"] === "string") out["mode"] = search["mode"];
    if (typeof search["ref"] === "string") out["ref"] = search["ref"];
    if (typeof search["session"] === "string") out["session"] = search["session"];
    return out;
  },
};

const GOLDEN_FIELD_CLASS =
  "border-golden/40 bg-background/80 hover:border-golden/60 transition-colors focus-visible:border-golden focus-visible:ring-golden/30 focus-visible:ring-2 shadow-sm";

export const Route = createFileRoute("/auth")({
  ...searchSchema,
  loader: ({ context }) => {
    void context.queryClient.prefetchQuery(outletsQuery);
    return [];
  },
  head: () => ({
    meta: [
      { title: "Campus Delight — The All-in-One Food App" },
      {
        name: "description",
        content:
          "Join with my referral link to unlock your welcome food bonus, flexible Food plans, and Eat Now & Pay Later at your campus outlet.",
      },
      { property: "og:title", content: "Campus Delight — The All-in-One Food App" },
      {
        property: "og:description",
        content:
          "Join with my referral link to unlock your welcome food bonus, flexible Food plans, and Eat Now & Pay Later at your campus outlet.",
      },
      { property: "og:type", content: "website" },
      { property: "og:url", content: "https://www.campusdelight.net/auth" },
      { property: "og:image", content: "https://www.campusdelight.net/og-image.jpg" },
      { name: "twitter:card", content: "summary_large_image" },
      { name: "twitter:image", content: "https://www.campusdelight.net/og-image.jpg" },
    ],
  }),
  component: AuthPage,
  errorComponent: ({ error }) => { const copy = formatFoodieError(error, { fallback: "This page could not load. Please try again." }); return <div role="alert" className="p-6 text-destructive"><p className="font-semibold">{copy.title}</p><p className="mt-1">{copy.description}</p></div>; },
  notFoundComponent: () => <div className="p-6">Campus Delight account page not found.</div>,
});

function AuthPage() {
  const navigate = useNavigate();
  const { data: outlets = [], isLoading: outletsLoading } = useQuery(outletsQuery);
  const search = Route.useSearch();
  const initialMode = search["mode"];
  const ref = search["ref"] ?? "";
  const arrivedAfterSessionTimeout = search["session"] === "timeout";
  const getRole = useServerFn(getMyRole);
  const welcomeReceipt = useServerFn(acknowledgeRegistrationRewards);

  const [mode, setMode] = useState<"signin" | "signup">(initialMode === "signup" ? "signup" : "signin");
  const [firstName, setFirstName] = useState("");
  const [lastName, setLastName] = useState("");
  const [phone, setPhone] = useState("");
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [outletId, setOutletId] = useState("");
  const [gender, setGender] = useState("");
  const [dob, setDob] = useState("");
  const [referralCode, setReferralCode] = useState(ref.toUpperCase());
  const [busy, setBusy] = useState(false);
  const [step, setStep] = useState<1 | 2>(1);
  const [showReferral, setShowReferral] = useState(Boolean(ref));
  const [showExtras, setShowExtras] = useState(false);
  const [awaitingConfirm, setAwaitingConfirm] = useState(false);
  const [errors, setErrors] = useState<FormErrors>({});

  const phoneIsValid = (() => {
    if (!phone.trim()) return false;
    try {
      normalizeNigerianPhone(phone);
      return true;
    } catch {
      return false;
    }
  })();

  // Endowed progress: the pass starts 40% ready and fills as each step lands.
  const signupProgress = Math.min(
    100,
    40 +
      (firstName.trim() ? 10 : 0) +
      (email.trim() ? 10 : 0) +
      (password.length >= 8 ? 10 : 0) +
      (step === 2 ? 5 : 0) +
      (outletId ? 15 : 0) +
      (phoneIsValid ? 10 : 0),
  );

  const clearError = (field: keyof FormErrors) =>
    setErrors((prev) => {
      if (!(field in prev)) return prev;
      const next = { ...prev };
      delete next[field];
      return next;
    });

  const roleHome = (role: string): "/admin" | "/outlet" | "/dashboard" =>
    role === "central_admin" ? "/admin" : role.startsWith("outlet") ? "/outlet" : "/dashboard";

  async function afterSignIn() {
    const { data, error } = await supabase.auth.getUser();
    if (error) throw error;
    const { data: profile, error: profileError } = await supabase
      .from("profiles")
      .select("is_active")
      .eq("id", data.user.id)
      .single();
    if (profileError) throw profileError;
    if (!profile.is_active) {
      await supabase.auth.signOut();
      throw new Error("This account is frozen. Contact Headquarters for help.");
    }
    if (!hasConfirmedEmail(data.user)) {
      setAwaitingConfirm(true);
      return;
    }
    await welcomeReceipt().catch(() => {});
    const role = await getRole();
    await navigate({ to: roleHome(role) });
  }

  // Already signed in? Show a welcome-back screen and head straight to the right dashboard.
  const [restoreState, setRestoreState] = useState<"checking" | "ready" | "timedOut">(
    arrivedAfterSessionTimeout ? "timedOut" : "checking",
  );
  const [restoreAttempt, setRestoreAttempt] = useState(arrivedAfterSessionTimeout ? 0 : 1);
  const [welcomeName, setWelcomeName] = useState("");
  useEffect(() => {
    if (restoreAttempt === 0) return;
    let active = true;
    const stop = () => { if (active) setRestoreState("ready"); };
    void (async () => {
      const { session, timedOut } = await restoreSessionWithTimeout();
      if (timedOut) {
        if (active) setRestoreState("timedOut");
        return;
      }
      const user = session?.user ?? null;
      if (!active || !user || !hasConfirmedEmail(user)) return stop();
      setWelcomeName(greetingFirstName(user));
      const { data: profile } = await supabase
        .from("profiles")
        .select("is_active, full_name")
        .eq("id", user.id)
        .maybeSingle();
      if (!active) return;
      if (!greetingFirstName(user)) setWelcomeName(firstNameFromFullName(profile?.full_name));
      if (profile?.is_active === false) {
        await supabase.auth.signOut();
        return stop();
      }
      void welcomeReceipt().catch(() => {});
      const role = await getRole();
      if (active) await navigate({ to: roleHome(role) });
    })().catch(stop);
    return () => { active = false; };
  }, [getRole, navigate, restoreAttempt, welcomeReceipt]);

  const retrySessionRestore = () => {
    setWelcomeName("");
    setRestoreState("checking");
    setRestoreAttempt((attempt) => attempt + 1);
  };

  const continueToSignIn = () => {
    setWelcomeName("");
    setRestoreState("ready");
  };

  async function resendConfirmation() {
    setBusy(true);
    try {
      const { error } = await supabase.auth.resend({
        type: "signup",
        email: normalizeEmailAddress(email),
        options: { emailRedirectTo: `${window.location.origin}/auth` },
      });
      if (error) throw error;
      toast.success("Confirmation email sent. Please check your inbox and spam folder.");
    } catch (err) {
      showFoodieError(err, "Could not send the confirmation email");
    } finally {
      setBusy(false);
    }
  }

  async function submit(e: React.FormEvent) {
    e.preventDefault();

    const form = { firstName, lastName, email, phone, gender, dateOfBirth: dob, outletId, password, referralCode };
    const fieldErrors =
      mode === "signup"
        ? step === 1 ? validateSignUpStepOne(form) : validateSignUpForm(form)
        : validateSignInForm(email, password);
    const messages = Object.values(fieldErrors).filter(Boolean) as string[];
    if (messages.length > 0) {
      setErrors(fieldErrors);
      showFoodieError(messages[0]);
      return;
    }
    setErrors({});
    if (mode === "signup" && step === 1) {
      setStep(2);
      return;
    }

    setBusy(true);
    try {
      if (mode === "signup") {
        const { data, error } = await supabase.auth.signUp({
          email: normalizeEmailAddress(email),
          password,
          options: {
            emailRedirectTo: `${window.location.origin}/auth`,
            data: {
              full_name: `${firstName.trim()} ${lastName.trim()}`,
              first_name: firstName.trim(),
              last_name: lastName.trim(),
              phone: normalizeNigerianPhone(phone),
              gender: gender || undefined,
              date_of_birth: dob || undefined,
              accepted_terms_at: new Date().toISOString(),
              outlet_id: outletId,
              referral_code: referralCode.trim().toUpperCase() || undefined,
            },
          },
        });
        if (error) throw error;
        if (data.session) {
          await afterSignIn();
        } else {
          setAwaitingConfirm(true); // email confirmation is on: the link creates the session
        }
      } else {
        const credentials = validateSignInCredentials(email, password);
        const { error } = await supabase.auth.signInWithPassword({
          ...credentials,
        });
        if (error?.code === "email_not_confirmed") {
          setAwaitingConfirm(true);
          return;
        }
        if (error) throw error;
        await afterSignIn();
      }
    } catch (err) {
      showFoodieError(err, "Something went wrong");
    } finally {
      setBusy(false);
    }
  }

  if (restoreState === "timedOut" && !awaitingConfirm) {
    return (
      <CenterCard>
        <div role="alert" aria-live="polite">
          <h1 className="font-display text-2xl font-bold">Still checking your session</h1>
          <p className="mt-2 text-sm text-muted-foreground">
            Session restore is taking longer than expected. You can try again or continue to sign in below.
          </p>
        </div>
        <Button className="mt-6 w-full" onClick={retrySessionRestore}>Retry</Button>
        <Button variant="outline" className="mt-3 w-full" onClick={continueToSignIn}>
          Continue to sign in
        </Button>
      </CenterCard>
    );
  }

  if (restoreState === "checking" && !awaitingConfirm) {
    return (
      <CenterCard>
        <Loader2 className="mx-auto h-10 w-10 animate-spin text-primary" />
        <h1 className="mt-4 font-display text-2xl font-bold">
          {welcomeName ? `Welcome back, ${welcomeName}!` : "Welcome back!"}
        </h1>
        <p className="mt-2 text-sm text-muted-foreground">Loading your meals…</p>
      </CenterCard>
    );
  }

  if (awaitingConfirm) {
    return (
      <CenterCard>
        <div className="fixed top-4 right-4 z-50"><ThemeToggle /></div>
        <MailCheck className="mx-auto h-10 w-10 text-primary" />
        <h1 className="mt-4 font-display text-2xl font-bold">Check your email</h1>
        <p className="mt-2 text-sm text-muted-foreground">
          We sent a confirmation link to <span className="font-semibold text-foreground">{email}</span>.
          Confirm your email address before signing in to Campus Delight. Check your spam folder if the email is missing.
        </p>
        <Button className="mt-6 w-full" disabled={busy} onClick={resendConfirmation}>
          {busy && <Loader2 className="mr-2 h-4 w-4 animate-spin" />}
          Resend confirmation email
        </Button>
        <Button variant="outline" className="mt-3 w-full" disabled={busy} onClick={() => {
          setMode("signin");
          setPassword("");
          setStep(1);
          setAwaitingConfirm(false);
        }}>
          Back to sign in
        </Button>
      </CenterCard>
    );
  }

  return (
    <div className="min-h-screen bg-canvas px-4 py-6 sm:py-10">
      <div className="fixed top-4 right-4 z-50"><ThemeToggle /></div>
      <div className="mx-auto grid w-full max-w-5xl overflow-hidden rounded-[2rem] bg-card shadow-soft lg:grid-cols-[minmax(0,1fr)_minmax(0,1.05fr)]">
        <aside className="relative hidden overflow-hidden bg-gradient-brand p-8 text-primary-foreground lg:flex lg:flex-col lg:justify-between">
          <picture><source media="(min-width: 1024px)" srcSet={heroImg.url} /><img width={1200} height={640} decoding="async" alt="" className="absolute inset-0 h-full w-full object-cover opacity-25" /></picture>
          <div className="relative">
            <Link to="/" className="inline-flex items-center gap-3">
              <img src={logoImg.url} width={256} height={256} decoding="async" alt="Campus Delight logo" className="h-14 w-14 rounded-full ring-4 ring-primary-foreground/30" />
              <span className="font-display text-xl font-bold">Campus Delight</span>
            </Link>
          </div>
          <div className="relative">
            <span className="inline-block rounded-full bg-golden px-3 py-1 text-xs font-bold text-primary-foreground">Eat Now & Pay Later</span>
            <h2 className="mt-4 font-display text-4xl font-bold leading-tight">Good food.<br />Every day on campus.</h2>
            <p className="mt-3 max-w-sm text-sm opacity-90">Join today and get {WELCOME_TOKENS.toLocaleString("en-NG")} welcome tokens, meal plans and a ₦2,100 starter Pay Later limit.</p>
            <div className="mt-6 grid grid-cols-3 gap-2 text-center">
              {[[WELCOME_TOKENS.toLocaleString("en-NG"), "Free tokens"], ["11", "Outlets"], ["₦2,100", "Starter limit"]].map(([v, l]) => (
                <div key={l} className="rounded-2xl bg-primary-foreground/15 p-3 backdrop-blur">
                  <p className="font-display text-lg font-bold">{v}</p><p className="text-[11px] opacity-85">{l}</p>
                </div>
              ))}
            </div>
          </div>
        </aside>
        <div className="p-6 sm:p-10">
          <Link to="/" className="mb-6 flex flex-col items-center gap-2 lg:hidden">
            <img src={logoImg.url} width={256} height={256} decoding="async" alt="Campus Delight logo" className="h-20 w-20 rounded-full shadow-glow" />
            <span className="font-display text-xl font-bold">Campus Delight</span>
          </Link>
          {mode === "signup" && (
            <div className="mb-4 flex items-center gap-2 rounded-full border border-golden/50 bg-golden/10 px-3 py-2 text-xs font-bold text-golden shadow-sm animate-in fade-in slide-in-from-top-1 duration-300">
              <Gift className="size-4 shrink-0" aria-hidden="true" />
              <span>Complete sign-up and get {WELCOME_TOKENS.toLocaleString("en-NG")} Welcome Food Tokens</span>
            </div>
          )}
          <h1 className="font-display text-2xl font-bold">{mode === "signin" ? "Welcome back 👋" : "Create your account 🍛"}</h1>
          <p className="mt-1 mb-6 text-sm text-muted-foreground">{mode === "signin" ? "Sign in to order, top up and track your meals." : "Two quick steps and your welcome tokens are yours."}</p>
          <div className="mb-6 grid grid-cols-2 gap-1 rounded-xl bg-muted p-1">
            {(["signin", "signup"] as const).map((m) => (
              <Button
                key={m}
                type="button"
                variant={mode === m ? "default" : "ghost"}
                onClick={() => { setMode(m); setStep(1); setErrors({}); }}
                className={`rounded-lg py-2 text-sm font-semibold transition-colors ${mode === m ? "bg-primary text-primary-foreground" : "text-muted-foreground"}`}
              >
                {m === "signin" ? "Sign in" : "Create account"}
              </Button>
            ))}
          </div>

          <form onSubmit={submit} noValidate className="space-y-4">
            {mode === "signup" && (
              <DiningPassPreview
                name={[firstName.trim(), lastName.trim()].filter(Boolean).join(" ")}
                outletName={outlets.find((o) => o.id === outletId)?.name ?? ""}
                tokens={WELCOME_TOKENS}
                progress={signupProgress}
                stamped={Boolean(outletId)}
              />
            )}
            {mode === "signin" && (
              <div>
                <Label htmlFor="email">Email address <Required /></Label>
                <Input id="email" type="email" autoComplete="email" value={email} onChange={(e) => { setEmail(e.target.value); clearError("email"); }} className={GOLDEN_FIELD_CLASS} required aria-required="true" aria-invalid={Boolean(errors.email)} placeholder="you@example.com" />
                <FieldError message={errors.email} />
              </div>
            )}
            {mode === "signup" && step === 1 && (
              <div key="step-1" className="space-y-4 animate-in fade-in slide-in-from-left-4 duration-300">
                <p className="text-xs font-semibold uppercase tracking-wider text-golden">Step 1 of 2 · Claim your pass</p>
                <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
                  <div>
                    <Label htmlFor="firstName">First name <Required /></Label>
                    <Input id="firstName" autoComplete="given-name" value={firstName} onChange={(e) => { setFirstName(e.target.value); clearError("firstName"); }} className={GOLDEN_FIELD_CLASS} required aria-required="true" aria-invalid={Boolean(errors.firstName)} placeholder="Ada" />
                    <FieldError message={errors.firstName} />
                  </div>
                  <div>
                    <Label htmlFor="lastName">Last name <Required /></Label>
                    <Input id="lastName" autoComplete="family-name" value={lastName} onChange={(e) => { setLastName(e.target.value); clearError("lastName"); }} className={GOLDEN_FIELD_CLASS} required aria-required="true" aria-invalid={Boolean(errors.lastName)} placeholder="Obi" />
                    <FieldError message={errors.lastName} />
                  </div>
                </div>
                <div>
                  <Label htmlFor="email">Email address <Required /></Label>
                  <Input id="email" type="email" autoComplete="email" value={email} onChange={(e) => { setEmail(e.target.value); clearError("email"); }} className={GOLDEN_FIELD_CLASS} required aria-required="true" aria-invalid={Boolean(errors.email)} placeholder="you@example.com" />
                  <FieldError message={errors.email} />
                </div>
              </div>
            )}
            {(mode === "signin" || step === 1) && (
              <div>
                <Label htmlFor="password">Password <Required /></Label>
                <PasswordInput id="password" autoComplete={mode === "signin" ? "current-password" : "new-password"} value={password} onChange={(e) => { setPassword(e.target.value); clearError("password"); }} className={GOLDEN_FIELD_CLASS} required aria-required="true" aria-invalid={Boolean(errors.password)} minLength={mode === "signup" ? 8 : undefined} placeholder="••••••••" />
                <FieldError message={errors.password} />
                {mode === "signup" && <PasswordStrengthMeter password={password} />}
              </div>
            )}
            {mode === "signup" && step === 2 && (
              <div key="step-2" className="space-y-4 animate-in fade-in slide-in-from-right-4 duration-300">
                <div className="flex items-center justify-between gap-2">
                  <p className="text-xs font-semibold uppercase tracking-wider text-golden">Step 2 of 2 · Pick your kitchen</p>
                  <Button type="button" variant="ghost" size="sm" onClick={() => { setStep(1); setErrors({}); }}>
                    <ArrowLeft className="mr-1 size-4" aria-hidden="true" />Back
                  </Button>
                </div>
                <fieldset>
                  <legend className="mb-2 text-sm font-medium">Your campus outlet <Required /></legend>
                  {outletsLoading && <p className="text-sm text-muted-foreground">Loading outlets…</p>}
                  <div role="radiogroup" aria-label="Your campus outlet" className="grid max-h-64 grid-cols-1 gap-2 overflow-y-auto pr-1 sm:grid-cols-2">
                    {outlets.map((o) => {
                      const active = o.id === outletId;
                      return (
                        <button
                          key={o.id}
                          type="button"
                          role="radio"
                          aria-checked={active}
                          onClick={() => { setOutletId(o.id); clearError("outletId"); }}
                          className={`min-w-0 rounded-xl border p-3 text-left text-sm transition-all duration-200 active:scale-[0.97] ${active ? "border-primary bg-primary/10 ring-2 ring-primary/30" : "border-border bg-background/70 hover:border-golden/60"}`}
                        >
                          <span className="block truncate font-semibold">{active ? "✓ " : "🍛 "}{o.name}</span>
                          {o.location && <span className="block truncate text-xs text-muted-foreground">{o.location}</span>}
                        </button>
                      );
                    })}
                  </div>
                  <FieldError message={errors.outletId} />
                </fieldset>
                <div>
                  <Label htmlFor="phone">Phone number <Required /></Label>
                  <div className="relative">
                    <Input id="phone" type="tel" autoComplete="tel" inputMode="tel" value={phone} onChange={(e) => { setPhone(e.target.value); clearError("phone"); }} className={`${GOLDEN_FIELD_CLASS} pr-10`} required aria-required="true" aria-invalid={Boolean(errors.phone)} placeholder="0803 000 0000" />
                    {phoneIsValid && <CheckCircle2 className="absolute right-3 top-1/2 size-4 -translate-y-1/2 text-primary animate-in zoom-in duration-200" aria-hidden="true" />}
                  </div>
                  <FieldError message={errors.phone} />
                  <p className="mt-1 text-xs text-muted-foreground">For delivery updates and unlocking Pay Later.</p>
                </div>
                {showReferral ? (
                  <div className="animate-in fade-in slide-in-from-top-1 duration-200">
                    <Label htmlFor="referral">Friend's referral code <span className="font-normal text-muted-foreground">(optional)</span></Label>
                    <Input id="referral" value={referralCode} onChange={(e) => setReferralCode(e.target.value.toUpperCase())} className={GOLDEN_FIELD_CLASS} placeholder="CD482901" />
                    {referralCode.trim() && <p className="mt-1.5 text-xs font-semibold text-primary">🎉 Referral linked — your friend gets rewarded when you order.</p>}
                  </div>
                ) : (
                  <button type="button" onClick={() => setShowReferral(true)} className="text-sm font-semibold text-primary underline-offset-2 hover:underline">Have a friend's referral code?</button>
                )}
                <div className="rounded-xl border border-dashed border-golden/50">
                  <button type="button" onClick={() => setShowExtras((v) => !v)} aria-expanded={showExtras} className="flex w-full items-center justify-between gap-2 p-3 text-left text-sm">
                    <span className="min-w-0"><span className="font-semibold">🎂 Birthday & avatar</span> <span className="text-muted-foreground">(optional — add now or later)</span></span>
                    <ChevronDown className={`size-4 shrink-0 transition-transform ${showExtras ? "rotate-180" : ""}`} aria-hidden="true" />
                  </button>
                  {showExtras && (
                    <div className="grid grid-cols-1 gap-3 px-3 pb-3 sm:grid-cols-2 animate-in fade-in slide-in-from-top-1 duration-200">
                      <div>
                        <Label htmlFor="gender">Gender</Label>
                        <Select value={gender} onValueChange={(v) => { setGender(v); clearError("gender"); }}>
                          <SelectTrigger id="gender" className={`w-full ${GOLDEN_FIELD_CLASS}`} aria-invalid={Boolean(errors.gender)}>
                            <SelectValue placeholder="Select" />
                          </SelectTrigger>
                          <SelectContent>
                            <SelectItem value="male">Male</SelectItem>
                            <SelectItem value="female">Female</SelectItem>
                          </SelectContent>
                        </Select>
                        <FieldError message={errors.gender} />
                      </div>
                      <div>
                        <Label id="dob-label">Date of birth</Label>
                        <DobSelects value={dob} onChange={(v) => { setDob(v); clearError("dateOfBirth"); }} invalid={Boolean(errors.dateOfBirth)} />
                        <FieldError message={errors.dateOfBirth} />
                        {dob && <p className="mt-1.5 text-xs font-semibold text-primary">We'll celebrate you on your birthday! 🎂</p>}
                      </div>
                    </div>
                  )}
                </div>
              </div>
            )}
            <Button type="submit" className="h-11 w-full rounded-2xl text-base shadow-glow" disabled={busy}>
              {busy && <Loader2 className="mr-2 h-4 w-4 animate-spin" />}
              {mode === "signin" ? "Sign in" : step === 1 ? `Claim my ${WELCOME_TOKENS.toLocaleString("en-NG")} tokens →` : "Enter Campus Delight 🍛"}
            </Button>
            {mode === "signup" && step === 2 && (
              <p className="text-center text-xs text-muted-foreground">
                By creating your account you agree to the <Link to="/terms" target="_blank" className="font-semibold text-primary underline-offset-2 hover:underline">Terms and Conditions</Link> and the <Link to="/privacy" target="_blank" className="font-semibold text-primary underline-offset-2 hover:underline">Privacy Policy</Link>.
              </p>
            )}
          </form>
          {mode === "signin" && (
            <p className="mt-4 text-center text-sm text-muted-foreground">
              Forgot your password?{" "}
              <Link to="/reset-password" className="font-semibold text-primary">Reset it</Link>
            </p>
          )}
          <div className="mt-5"><LegalLinks /></div>
        </div>
      </div>
    </div>
  );
}

function Required() {
  return <span aria-hidden="true" className="text-destructive">*</span>;
}

const DOB_MONTHS = [
  ["01", "January"], ["02", "February"], ["03", "March"], ["04", "April"],
  ["05", "May"], ["06", "June"], ["07", "July"], ["08", "August"],
  ["09", "September"], ["10", "October"], ["11", "November"], ["12", "December"],
] as const;

const DOB_YEARS = Array.from({ length: 2010 - 1950 + 1 }, (_, i) => String(2010 - i));

function daysInMonth(year: string, month: string): number {
  if (!month) return 31;
  const m = Number(month);
  if (m === 2) {
    const y = Number(year) || 2000;
    return y % 4 === 0 && (y % 100 !== 0 || y % 400 === 0) ? 29 : 28;
  }
  return [4, 6, 9, 11].includes(m) ? 30 : 31;
}

function DobSelects({ value, onChange, invalid }: { value: string; onChange: (v: string) => void; invalid: boolean }) {
  const [parts, setParts] = useState<[string, string, string]>(() => {
    const [y = "", m = "", d = ""] = value ? value.split("-") : [];
    return [y, m, d];
  });
  const [year, month, day] = parts;
  const maxDay = daysInMonth(year, month);

  const update = (y: string, m: string, d: string) => {
    if (d && Number(d) > daysInMonth(y, m)) d = "";
    setParts([y, m, d]);
    onChange(y && m && d ? `${y}-${m}-${d}` : "");
  };

  return (
    <div className="grid grid-cols-3 gap-2" role="group" aria-labelledby="dob-label" aria-required="true" aria-invalid={invalid}>
      <Select value={year} onValueChange={(v) => update(v, month, day)}>
        <SelectTrigger aria-label="Birth year" className={`w-full ${GOLDEN_FIELD_CLASS}`}>
          <SelectValue placeholder="Year" />
        </SelectTrigger>
        <SelectContent className="max-h-64">
          {DOB_YEARS.map((y) => <SelectItem key={y} value={y}>{y}</SelectItem>)}
        </SelectContent>
      </Select>
      <Select value={month} onValueChange={(v) => update(year, v, day)}>
        <SelectTrigger aria-label="Birth month" className={`w-full ${GOLDEN_FIELD_CLASS}`}>
          <SelectValue placeholder="Month" />
        </SelectTrigger>
        <SelectContent className="max-h-64">
          {DOB_MONTHS.map(([v, label]) => <SelectItem key={v} value={v}>{label}</SelectItem>)}
        </SelectContent>
      </Select>
      <Select value={day} onValueChange={(v) => update(year, month, v)}>
        <SelectTrigger aria-label="Birth day" className={`w-full ${GOLDEN_FIELD_CLASS}`}>
          <SelectValue placeholder="Day" />
        </SelectTrigger>
        <SelectContent className="max-h-64">
          {Array.from({ length: maxDay }, (_, i) => String(i + 1).padStart(2, "0")).map((d) => (
            <SelectItem key={d} value={d}>{Number(d)}</SelectItem>
          ))}
        </SelectContent>
      </Select>
    </div>
  );
}

function FieldError({ message }: { message?: string | undefined }) {
  if (!message) return null;
  return <p className="mt-1 text-xs font-medium text-destructive">{message}</p>;
}

function CenterCard({ children }: { children: React.ReactNode }) {
  return (
    <div className="flex min-h-screen items-center justify-center bg-secondary/30 px-4">
      <div className="fixed top-4 right-4 z-50"><ThemeToggle /></div>
      <div className="w-full max-w-md rounded-3xl border border-border bg-card p-8 text-center shadow-sm">{children}</div>
    </div>
  );
}
