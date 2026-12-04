import requests from "./httpService";
import { adaptCategory, slugify } from "./adapters";

// Grossimarché categories are flat (name, slug, icon, displayOrder, active). The Kachabazar
// forms send a richer, multilingual shape; map it down to the backend CategoryRequest here.
const toCategoryRequest = (body, existing) => {
  const name =
    typeof body.name === "object"
      ? body.name?.en || Object.values(body.name || {})[0] || ""
      : body.name || "";
  const icon = body.icon || existing?.icon || "";
  // The picture wins over the pictogram in the shop; the icon stays as the fallback for the
  // categories created before uploads existed, so nothing is wiped by an edit.
  const imageUrl = body.imageUrl ?? existing?.imageUrl ?? "";
  return {
    name,
    // Blank asks the server to translate on save; a value is the wording to keep. Carried from
    // `existing` on a status toggle so flipping a category visible does not wipe its Arabic.
    nameAr: body.nameAr ?? existing?.nameAr ?? "",
    slug: body.slug || existing?.slug || slugify(name),
    // The backend icon column is short (60 chars) - keep an icon name/emoji, not a long URL.
    icon: icon.length > 60 ? "" : icon,
    imageUrl: imageUrl || null,
    displayOrder: Number(body.displayOrder ?? existing?.displayOrder ?? 0),
    active: body.status ? body.status === "show" : body.active !== false,
  };
};

const CategoryServices = {
  // Admin listing returns every category (active + inactive).
  getAllCategory: async () => {
    const res = await requests.get("/admin/categories");
    return (Array.isArray(res) ? res : res?.content ?? []).map(adaptCategory);
  },

  getAllCategories: async () => {
    const res = await requests.get("/admin/categories");
    return (Array.isArray(res) ? res : res?.content ?? []).map(adaptCategory);
  },

  getCategoryById: async (id) => {
    const res = await requests.get("/admin/categories");
    const match = (Array.isArray(res) ? res : res?.content ?? [])
      .map(adaptCategory)
      .find((c) => c._id === id);
    // The submit hook reads name/description as language maps.
    return match
      ? { ...match, description: { en: "" }, parentId: undefined, parentName: "Home" }
      : {};
  },

  addCategory: async (body) =>
    requests.post("/admin/categories", toCategoryRequest(body)),

  addAllCategory: async (body) => requests.post("/admin/categories", body),

  updateCategory: async (id, body) => {
    const current = await CategoryServices.getCategoryById(id);
    return requests.put(`/admin/categories/${id}`, toCategoryRequest(body, current));
  },

  updateStatus: async (id, body) => {
    const current = await CategoryServices.getCategoryById(id);
    return requests.put(
      `/admin/categories/${id}`,
      toCategoryRequest({ ...current, status: body?.status }, current)
    );
  },

  /** Multipart upload; the server answers with the stored URL. */
  uploadImage: async (id, file) => {
    const fd = new FormData();
    fd.append("file", file);
    return requests.post(`/admin/categories/${id}/image`, fd);
  },

  /**
   * Remove a category. `withProducts` takes its products with it - the server still refuses
   * if one of them is held by a bundle offer.
   */
  deleteCategory: async (id, withProducts = false) =>
    requests.delete(`/admin/categories/${id}?withProducts=${withProducts ? "true" : "false"}`),

  updateManyCategory: async () => ({ message: "Bulk update is not supported." }),

  deleteManyCategory: async (body) => {
    const ids = body?.ids || [];
    await Promise.all(ids.map((id) => requests.delete(`/admin/categories/${id}`)));
    return { message: "Catégories supprimées" };
  },
};

export default CategoryServices;
