import { StyleSheet, View } from "react-native";

import { ScreenContainer } from "@/components/screen-container";

const BACKGROUND = "#121417";
const ACCENT = "#0A7EA4";

/**
 * شاشة البداية الفارغة: مساحة هادئة جاهزة لإضافة وظائف التطبيق لاحقًا.
 */
export default function HomeScreen() {
  return (
    <ScreenContainer
      containerClassName="bg-[#121417]"
      safeAreaClassName="bg-[#121417]"
      className="p-0"
    >
      <View style={[styles.emptySurface, { backgroundColor: BACKGROUND }]}>
        <View style={[styles.mark, { backgroundColor: ACCENT }]} />
      </View>
    </ScreenContainer>
  );
}

const styles = StyleSheet.create({
  emptySurface: {
    flex: 1,
    alignItems: "center",
    justifyContent: "center",
  },
  mark: {
    width: 28,
    height: 4,
    borderRadius: 2,
    opacity: 0.72,
  },
});
