import React from "react";

//internal import
import Layout from "@layout/Layout";
import PageHeader from "@components/header/PageHeader";

/**
 * How a customer gets their account erased, written out as a public page.
 *
 * Google Play asks for this URL from any app that lets people open an account, and it has to
 * be readable without signing in - which is the whole point of it: somebody who has lost
 * access to their account still needs a way to ask.
 *
 * The text is written here rather than pulled from the store settings, unlike the privacy and
 * terms pages. A page that renders empty on the day the CMS is silent would fail the review,
 * and this one is a promise to the customer, not a notice the shop edits week to week.
 */
const AccountDeletion = () => {
  return (
    <Layout
      title="Supprimer mon compte"
      description="Comment demander la suppression de votre compte Market Food et des données associées."
    >
      <PageHeader title="Suppression du compte" />

      <div className="bg-white">
        <div className="mx-auto max-w-3xl px-4 py-10 sm:px-6 lg:py-16 leading-7 text-gray-700">
          <p>
            Cette page explique comment demander la suppression de votre compte{" "}
            <strong>Market Food</strong> — application Android{" "}
            <span className="whitespace-nowrap">ma.marketfood.app</span>, éditée
            par Market Food, EL Alia N 141, Mohammedia — et des données qui y
            sont rattachées.
          </p>

          <h2 className="mt-10 mb-3 text-lg font-semibold text-gray-900">
            1. Depuis l&apos;application
          </h2>
          <ol className="list-decimal space-y-1 pl-6">
            <li>Ouvrez l&apos;application Market Food et connectez-vous.</li>
            <li>
              Ouvrez l&apos;onglet <strong>Mon compte</strong>.
            </li>
            <li>
              Tout en bas de la page, appuyez sur{" "}
              <strong>Supprimer mon compte</strong>.
            </li>
            <li>
              Confirmez. La suppression est immédiate et votre session est
              fermée.
            </li>
          </ol>

          <h2 className="mt-10 mb-3 text-lg font-semibold text-gray-900">
            2. Par e-mail
          </h2>
          <p>
            Si vous n&apos;avez plus accès à l&apos;application, écrivez à{" "}
            <a
              href="mailto:marketfood98@gmail.com"
              className="font-medium text-emerald-700 underline"
            >
              marketfood98@gmail.com
            </a>{" "}
            depuis l&apos;adresse e-mail de votre compte, avec pour objet
            « Suppression de compte ». Nous vérifions qu&apos;il s&apos;agit bien
            de vous, puis la demande est traitée sous 30 jours au plus tard.
          </p>

          <h2 className="mt-10 mb-3 text-lg font-semibold text-gray-900">
            3. Ce qui est supprimé
          </h2>
          <ul className="list-disc space-y-1 pl-6">
            <li>Votre nom, le nom de votre commerce et son type d&apos;activité</li>
            <li>Votre adresse e-mail et votre numéro de téléphone</li>
            <li>Vos adresses de livraison</li>
            <li>Le contenu de votre panier et vos listes</li>
            <li>
              Les appareils enregistrés pour recevoir les notifications, qui
              cessent aussitôt d&apos;en recevoir
            </li>
            <li>
              Votre mot de passe et toutes vos sessions ouvertes, sur tous vos
              appareils
            </li>
          </ul>
          <p className="mt-4">
            Le compte ne peut plus servir à se connecter, et ces données ne sont
            plus rattachées à vous.
          </p>

          <h2 className="mt-10 mb-3 text-lg font-semibold text-gray-900">
            4. Ce qui est conservé, et pour combien de temps
          </h2>
          <p>
            Les <strong>commandes et factures</strong> déjà passées sont
            conservées, détachées de votre identité : produits, quantités,
            montants et dates restent lisibles, mais plus en votre nom. Une
            facture est une pièce comptable que le commerce est tenu de garder{" "}
            <strong>dix ans</strong> au titre de ses obligations comptables et
            fiscales au Maroc. Passé ce délai, elles sont détruites.
          </p>
          <p className="mt-4">
            Les journaux techniques de sécurité (horodatage, adresse IP) sont
            conservés <strong>douze mois</strong>, puis effacés.
          </p>
          <p className="mt-4">
            Aucune donnée n&apos;est vendue ni transmise à un tiers à des fins
            commerciales, avant comme après la suppression. Voir notre{" "}
            <a
              href="/privacy-policy"
              className="font-medium text-emerald-700 underline"
            >
              politique de confidentialité
            </a>
            .
          </p>

          <h2 className="mt-10 mb-3 text-lg font-semibold text-gray-900">
            5. Une question
          </h2>
          <p>
            Market Food — EL Alia N 141, Mohammedia, Maroc
            <br />
            <a
              href="mailto:marketfood98@gmail.com"
              className="font-medium text-emerald-700 underline"
            >
              marketfood98@gmail.com
            </a>{" "}
            — +212 605 477 544
          </p>
        </div>
      </div>
    </Layout>
  );
};

export default AccountDeletion;
