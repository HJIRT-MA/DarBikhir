package com.darbikhir.chat.service;

import com.darbikhir.security.AppRole;
import com.darbikhir.security.SecurityUtils;
import org.springframework.core.io.ClassPathResource;
import org.springframework.security.core.Authentication;
import org.springframework.stereotype.Component;
import tools.jackson.core.type.TypeReference;
import tools.jackson.databind.ObjectMapper;

import java.io.IOException;
import java.io.InputStream;
import java.io.UncheckedIOException;
import java.util.List;
import java.util.Locale;
import java.util.Optional;
import java.util.stream.Collectors;
import java.util.stream.Stream;

/** The features that really exist in the application, with their screens and the labels of their buttons. */
@Component
public class AppGuide {

    private static final String FILE = "chat/app-guide.json";
    private static final String BECOME_OWNER = "BECOME_OWNER";
    private static final String BECOME_SEMSAR = "BECOME_SEMSAR";

    private final List<Topic> topics;

    public AppGuide(ObjectMapper objectMapper) {
        try (InputStream file = new ClassPathResource(FILE).getInputStream()) {
            this.topics = objectMapper.readValue(file, new TypeReference<List<Topic>>() {
            });
        } catch (IOException ex) {
            throw new UncheckedIOException("Cannot read " + FILE, ex);
        }
    }

    /** Who can open the screen of a topic. */
    enum Access {
        PUBLISHER,
        SEMSAR
    }

    /**
     * @param about  what the topic is about, for the model
     * @param access null for every member
     */
    record Topic(String topic, String about, String button, String route, Access access, List<String> steps) {
    }

    /** "PUBLISH_LISTING: publish or create a rental listing; ..." */
    String summary() {
        return topics.stream().map(topic -> topic.topic() + ": " + topic.about()).collect(Collectors.joining("; "));
    }

    List<String> names() {
        return topics.stream().map(Topic::topic).toList();
    }

    /** The steps for this member: whoever lacks the role first learns how to get it, and gets that button. */
    Optional<Topic> find(String name, Authentication member) {
        return byName(name).map(topic -> {
            if (topic.access() == null || canOpen(topic.access(), member)) {
                return topic;
            }
            Topic first = byName(topic.access() == Access.SEMSAR ? BECOME_SEMSAR : BECOME_OWNER).orElseThrow();
            return new Topic(topic.topic(), topic.about(), first.button(), first.route(), null,
                    Stream.concat(first.steps().stream(), topic.steps().stream()).toList());
        });
    }

    private Optional<Topic> byName(String name) {
        String wanted = name.trim().toUpperCase(Locale.ROOT);
        return topics.stream().filter(topic -> topic.topic().equals(wanted)).findFirst();
    }

    private static boolean canOpen(Access access, Authentication member) {
        return SecurityUtils.hasRole(member, AppRole.SEMSAR)
                || (access == Access.PUBLISHER && SecurityUtils.hasRole(member, AppRole.OWNER));
    }
}
