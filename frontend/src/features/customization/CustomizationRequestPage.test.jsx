import "@testing-library/jest-dom/vitest";
import { cleanup, fireEvent, render, screen, waitFor } from "@testing-library/react";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { MemoryRouter } from "react-router-dom";
import CustomizationRequestPage from "./CustomizationRequestPage";

vi.mock("../../services/api", () => ({
  getPublicProduct: vi.fn(),
  submitCustomizationRequest: vi.fn(),
}));

import { submitCustomizationRequest } from "../../services/api";

beforeEach(() => {
  vi.clearAllMocks();
  submitCustomizationRequest.mockResolvedValue({
    customization: { id: "customization-a" },
    pendingOrderRequest: { id: "request-a" },
  });
});

afterEach(() => cleanup());

describe("CustomizationRequestPage", () => {
  it("submits the untouched default quantity as a number", async () => {
    render(
      <MemoryRouter>
        <CustomizationRequestPage />
      </MemoryRouter>,
    );

    expect(screen.getByLabelText(/Quantity/)).toHaveValue(1);
    fireEvent.change(screen.getByLabelText(/Product type/), {
      target: { value: "Crochet rose" },
    });
    fireEvent.click(screen.getByRole("button", { name: "Submit request" }));

    await waitFor(() => {
      expect(submitCustomizationRequest).toHaveBeenCalledTimes(1);
    });
    expect(submitCustomizationRequest).toHaveBeenCalledWith({
      productType: "Crochet rose",
      quantity: 1,
      size: null,
      colour: null,
      materials: null,
      budget: null,
      specialInstructions: null,
      requiredCompletionDate: null,
      deliveryAddress: null,
      referenceImages: [],
    });
    expect(typeof submitCustomizationRequest.mock.calls[0][0].quantity).toBe("number");
    expect(await screen.findByText("Request submitted")).toBeInTheDocument();
  });
});
