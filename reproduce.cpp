#include <vips/vips.h>
#include <cstdio>
#include <cstdlib>

int main(int argc, char **argv) {
    const char *filename = "heicBugOrig.heic";
    if (argc > 1) {
        filename = argv[1];
    }

    if (VIPS_INIT(argv[0])) {
        fprintf(stderr, "Failed to initialize libvips\n");
        return 1;
    }

    // Read the entire file into a memory buffer
    FILE *fp = fopen(filename, "rb");
    if (!fp) {
        fprintf(stderr, "Failed to open %s\n", filename);
        vips_shutdown();
        return 1;
    }

    fseek(fp, 0, SEEK_END);
    long file_size = ftell(fp);
    fseek(fp, 0, SEEK_SET);

    void *buf = malloc(file_size);
    if (!buf) {
        fprintf(stderr, "Failed to allocate %ld bytes\n", file_size);
        fclose(fp);
        vips_shutdown();
        return 1;
    }

    size_t bytes_read = fread(buf, 1, file_size, fp);
    fclose(fp);

    if ((long)bytes_read != file_size) {
        fprintf(stderr, "Failed to read entire file (read %zu of %ld bytes)\n",
                bytes_read, file_size);
        free(buf);
        vips_shutdown();
        return 1;
    }

    printf("Read %ld bytes from %s into memory buffer\n", file_size, filename);
    printf("Loading via vips_image_new_from_buffer() (generic foreign loader)...\n");

    // Load via the generic foreign buffer loader — this is the codepath with the bug
    VipsImage *image = vips_image_new_from_buffer(buf, file_size, "", NULL);
    if (!image) {
        fprintf(stderr, "vips_image_new_from_buffer() failed: %s\n",
                vips_error_buffer());
        vips_error_clear();
        free(buf);
        vips_shutdown();
        return 1;
    }

    printf("Success! Image loaded from buffer.\n");
    printf("  Width:          %d\n", vips_image_get_width(image));
    printf("  Height:         %d\n", vips_image_get_height(image));
    printf("  Bands:          %d\n", vips_image_get_bands(image));
    printf("  Format:         %s\n",
           vips_enum_nick(VIPS_TYPE_BAND_FORMAT, vips_image_get_format(image)));
    printf("  Interpretation: %s\n",
           vips_enum_nick(VIPS_TYPE_INTERPRETATION, vips_image_get_interpretation(image)));

    g_object_unref(image);
    free(buf);
    vips_shutdown();

    return 0;
}
